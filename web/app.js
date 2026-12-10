
import * as THREE from 'https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js';

const $ = id => document.getElementById(id);

const state = {
    current: null,
    prediction: null,
    alerts: [],
    mood: 'happy'
};

const moodInfo = {
    happy: {
        animal: 'CAT',
        label: 'HAPPY',
        desc: 'System healthy',
        color: '#6ee7b7',
        message: 'Everything looks good! Your system is healthy.'
    },
    tired: {
        animal: 'CAT',
        label: 'TIRED',
        desc: 'CPU or load is high',
        color: '#fbbf24',
        message: 'I am working hard. Give your processor a little rest.'
    },
    hungry: {
        animal: 'CAT',
        label: 'HUNGRY',
        desc: 'Disk space is running low',
        color: '#fb923c',
        message: 'My storage is almost full. Please free some disk space.'
    },
    feverish: {
        animal: 'CAT',
        label: 'FEVERISH',
        desc: 'Temperature is high',
        color: '#fb7185',
        message: 'I am getting hot! Check the cooling and temperature.'
    },
    scared: {
        animal: 'CAT',
        label: 'SCARED',
        desc: 'Security event detected',
        color: '#fb7185',
        message: 'The Guard Dog detected something suspicious.'
    },
    worried: {
        animal: 'CAT',
        label: 'WORRIED',
        desc: 'Brain predicts possible trouble',
        color: '#fbbf24',
        message: 'My recent measurements suggest trouble may be coming.'
    },
    sleeping: {
        animal: 'CAT',
        label: 'SLEEPING',
        desc: 'Low activity for several minutes',
        color: '#a78bfa',
        message: 'It is quiet right now. I am taking a little nap.'
    }
};

function num(v) {
    const n = Number(v);
    return Number.isFinite(n) ? n : null;
}

function first(obj, keys) {
    for (const k of keys) {
        const n = num(obj?.[k]);
        if (n !== null) return n;
    }
    return null;
}

function setMetric(prefix, value, detail = '') {
    $(prefix + '-value').textContent =
        value === null ? '—' : value.toFixed(1);

    const bar = $(prefix + '-bar');

    if (bar) {
        bar.style.width =
            (value === null ? 0 : Math.max(0, Math.min(100, value))) + '%';
    }

    const stateEl = $(prefix + '-state');

    if (stateEl) {
        stateEl.textContent =
            value === null ? 'N/A' :
            value >= 90 ? 'HIGH' :
            value >= 75 ? 'ELEVATED' : 'OK';
    }

    const detailEl = $(prefix + '-detail');

    if (detailEl) {
        detailEl.textContent =
            detail || (value === null ? 'No data' : 'Live metric');
    }
}

function chooseMood(c, p, sl, alerts) {
    const cpu = first(c, ['cpu', 'cpu_percent', 'cpu_usage']);
    const ram = first(c, ['memory_used', 'ram_used', 'memory_percent']);
    const disk = first(c, ['disk_used', 'disk_percent']);
    const temp = first(c, ['temperature', 'cpu_temperature']);

    const securityAlert = alerts?.some(x =>
        /failed-login|failed login|authentication failure|unauthorized|suspicious activity/i.test(String(x))
    );

    if (securityAlert) return 'scared';

    if (temp !== null && temp >= 80) return 'feverish';
    if (disk !== null && disk >= 90) return 'hungry';
    if (cpu !== null && cpu >= 70) return 'tired';

    if (sl?.sleeping) return 'sleeping';

    if (p?.mood === 'worried' || p?.state === 'TROUBLE') {
        return 'worried';
    }

    return 'happy';
}
function render(c, p, alerts, sl, history) {
    if (c) {
        const cpu = first(c, ['cpu', 'cpu_percent', 'cpu_usage']);
        const ram = first(c, ['memory_used', 'ram_used', 'memory_percent']);
        const disk = first(c, ['disk_used', 'disk_percent']);

        setMetric('cpu', cpu);
        setMetric('ram', ram);
        setMetric('disk', disk);

        const gpu = first(c, [
            'gpu',
            'gpu_usage',
            'gpu_percent',
            'gpu_utilization'
        ]);

        const gpuFound = !!c.gpu_detected;

        $('gpu-value').textContent =
            gpuFound ? (gpu === null ? 'Detected' : gpu.toFixed(1) + '%') : 'Not detected';

        $('gpu-bar').style.width =
            (gpu === null ? 0 : Math.max(0, Math.min(100, gpu))) + '%';

        $('gpu-state').textContent =
            !gpuFound ? 'NOT FOUND' :
            gpu === null ? 'DETECTED' :
            gpu >= 85 ? 'HIGH' : 'OK';

        $('gpu-vendor').textContent =
            c.gpu_name || c.gpu_vendor || 'GPU device';

        $('gpu-detail').textContent =
            gpu !== null
                ? 'Utilization · ' + (c.gpu_source || 'system')
                : (c.gpu_note || 'Device telemetry unavailable');

        const temp = first(c, ['temperature', 'cpu_temperature']);

        $('temp-value').textContent =
            temp === null ? '—' : temp.toFixed(1);

        $('temp-status').textContent =
            temp === null ? 'Sensor data unavailable' :
            temp >= 80 ? 'High temperature' :
            temp >= 70 ? 'Elevated temperature' :
            'Temperature normal';

        $('temp-bar').style.width =
            (temp === null ? 0 : Math.min(100, temp)) + '%';

        $('last-update').textContent =
            c.timestamp
                ? new Date(c.timestamp * 1000).toLocaleTimeString()
                : 'Data received';
    }

    const mood = chooseMood(c, p, sl, alerts);
    const info = moodInfo[mood];

    state.mood = mood;

    $('mood-label').textContent = info.label;
    $('mood-description').textContent = info.desc;
    $('mood-dot').style.background = info.color;

    $('pet-name').textContent = 'MY SYSPET';
    $('pet-message').textContent = info.message;

    $('prediction-mood').textContent =
        (p?.mood || 'WAITING').toString().toUpperCase();

    $('prediction-reason').textContent =
        p?.reason || 'Collecting real measurements.';

    $('prediction-horizon').textContent =
        p?.horizon_minutes ? `${p.horizon_minutes} minutes` : '—';

    const lines = (alerts || []).slice(-5).reverse();

    $('alert-count').textContent = lines.length;

    $('alerts-list').innerHTML = lines.length
        ? lines.map(x =>
            `<div class="alert-item">${escapeHtml(x.slice(0, 240))}</div>`
        ).join('')
        : '<div class="empty-state">No recent alerts.</div>';

    $('connection').textContent =
        c ? 'Live local data connected' : 'Waiting for local collector';

    $('load-value').textContent = c?.load ?? '—';

    $('process-count').textContent =
        `${c?.process_count ?? '—'} processes`;

    const downloadSpeed = first(c, ['network_rx_speed_mbps']);
    const uploadSpeed = first(c, ['network_tx_speed_mbps']);

    $('network-value').textContent =
        downloadSpeed !== null
            ? `${downloadSpeed.toFixed(3)} MB/s`
            : '—';

    $('network-detail').textContent =
        uploadSpeed !== null
            ? `Upload: ${uploadSpeed.toFixed(3)} MB/s`
            : 'Upload speed unavailable';

    $('network-detail').textContent +=
        c?.network_rx != null
            ? ` · Received ${(c.network_rx / 1048576).toFixed(1)} MB`
            : '';

    $('cpu-detail').textContent =
        `Load ${c?.load ?? '—'} · ${c?.process_count ?? '—'} processes`;

    $('ram-detail').textContent =
        c?.memory_used_gb != null
            ? `${c.memory_used_gb} / ${c.memory_total_gb} GB`
            : 'RAM used';

    $('disk-detail').textContent =
        c?.disk_free_percent != null
            ? `${c.disk_free_percent}% free`
            : 'Storage used';
}

function escapeHtml(s) {
    return s.replace(/[&<>"']/g, c => ({
        '&': '&amp;',
        '<': '&lt;',
        '>': '&gt;',
        '"': '&quot;',
        "'": '&#39;'
    }[c]));
}

async function load() {
    try {
        const [s, p, a, sl, h] = await Promise.all(
            [
                '/api/status',
                '/api/prediction',
                '/api/alerts',
                '/api/sleep',
                '/api/history'
            ].map(x =>
                fetch(x + '?ts=' + Date.now(), {
                    cache: 'no-store'
                })
            )
        );

        if (!s.ok) throw new Error('Local server unavailable');

        state.current = await s.json();

        state.prediction = p.ok ? await p.json() : null;

        const aj = a.ok ? await a.json() : { alerts: [] };
        const sj = sl.ok ? await sl.json() : {};
        const hj = h.ok ? await h.json() : {};

        render(
            state.current,
            state.prediction,
            aj.alerts || [],
            sj,
            hj
        );

    } catch (e) {
        $('connection').textContent = 'Local monitor is not running';
        console.warn('SysPet refresh:', e.message);
    }
}

setInterval(load, 3000);
load();

const host = $('pet-canvas');

const scene = new THREE.Scene();
scene.background = null;

const camera = new THREE.PerspectiveCamera(
    35,
    1,
    0.1,
    100
);

camera.position.set(0, 1.4, 7.8);

const renderer = new THREE.WebGLRenderer({
    alpha: true,
    antialias: true
});

renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.outputColorSpace = THREE.SRGBColorSpace;

host.appendChild(renderer.domElement);

scene.add(
    new THREE.HemisphereLight(0xc8e7ff, 0x24203e, 2.0)
);

const key = new THREE.DirectionalLight(0xffffff, 3.0);
key.position.set(3, 5, 5);
scene.add(key);

const rim = new THREE.PointLight(0x55ddee, 16, 12);
rim.position.set(-3, 2, 3);
scene.add(rim);

const floor = new THREE.Mesh(
    new THREE.CircleGeometry(1.55, 64),
    new THREE.MeshBasicMaterial({
        color: 0x293b63,
        transparent: true,
        opacity: 0.26
    })
);

floor.rotation.x = -Math.PI / 2;
floor.position.y = -1.05;
floor.scale.set(1.35, 1, 0.7);
scene.add(floor);

const petRoot = new THREE.Group();
scene.add(petRoot);

const mats = {
    fur: new THREE.MeshStandardMaterial({
        color: 0xf49b55,
        roughness: 0.75
    }),
    light: new THREE.MeshStandardMaterial({
        color: 0xffd2a1,
        roughness: 0.8
    }),
    dark: new THREE.MeshStandardMaterial({
        color: 0x34283a,
        roughness: 0.5
    }),
    white: new THREE.MeshStandardMaterial({
        color: 0xffffff
    }),
    black: new THREE.MeshStandardMaterial({
        color: 0x171827,
        roughness: 0.25
    }),
    pink: new THREE.MeshStandardMaterial({
        color: 0xf28ca7
    }),
    accent: new THREE.MeshStandardMaterial({
        color: 0x8ddcf0,
        metalness: 0.15,
        roughness: 0.35
    })
};

const sphere = new THREE.SphereGeometry(1, 32, 24);

function blob(parent, mat, pos, scale) {
    const m = new THREE.Mesh(sphere, mat);
    m.position.set(...pos);
    m.scale.set(...scale);
    parent.add(m);
    return m;
}

function makePet(type) {
    petRoot.clear();

    const g = new THREE.Group();
    petRoot.add(g);

    const animalMats = {
        cat: [0xf49b55, 0xffd2a1]
    }[type] || [0xf49b55, 0xffd2a1];

    const coat = new THREE.MeshStandardMaterial({
        color: animalMats[0],
        roughness: 0.78
    });

    const belly = new THREE.MeshStandardMaterial({
        color: animalMats[1],
        roughness: 0.82
    });

    blob(g, coat, [0, -0.28, 0], [0.92, 1.03, 0.68]);
    blob(g, belly, [0, -0.42, 0.48], [0.57, 0.65, 0.22]);
    blob(g, coat, [0, 0.73, 0.04], [0.73, 0.69, 0.62]);

    for (const s of [-1, 1]) {
        const ear = blob(
            g,
            coat,
            [s * 0.48, 1.25, 0.02],
            [0.25, 0.42, 0.18]
        );

        ear.rotation.z = -s * 0.22;

        blob(
            g,
            mats.pink,
            [s * 0.48, 1.27, 0.18],
            [0.12, 0.25, 0.04]
        );
    }

    blob(g, belly, [0, 0.52, 0.59], [0.32, 0.22, 0.25]);
    blob(g, mats.pink, [0, 0.64, 0.81], [0.08, 0.06, 0.05]);

    for (const s of [-1, 1]) {
        blob(
            g,
            mats.white,
            [s * 0.27, 0.82, 0.57],
            [0.145, 0.17, 0.08]
        );

        blob(
            g,
            mats.black,
            [s * 0.27, 0.81, 0.65],
            [0.075, 0.105, 0.045]
        );

        blob(
            g,
            coat,
            [s * 0.55, -0.93, 0.08],
            [0.25, 0.18, 0.3]
        );
    }

    blob(g, mats.dark, [0, 0.48, 0.73], [0.07, 0.055, 0.045]);

    const tail = blob(
        g,
        coat,
        [0.85, -0.55, -0.25],
        [0.25, 0.65, 0.24]
    );

    tail.rotation.z = -0.7;

    blob(
        g,
        belly,
        [0.98, -0.98, -0.25],
        [0.19, 0.2, 0.2]
    );

    const ring = new THREE.Mesh(
        new THREE.TorusGeometry(1.45, 0.012, 8, 80),
        new THREE.MeshBasicMaterial({
            color: 0x67e8f9,
            transparent: true,
            opacity: 0.28
        })
    );

    ring.rotation.x = 1.25;
    ring.position.y = -0.1;
    g.add(ring);

    g.userData.coat = coat;

    return g;
}

let activeType = 'cat';
let pet = makePet(activeType);
let clock = new THREE.Clock();

function resize() {
    const w = Math.max(1, host.clientWidth);
    const h = Math.max(1, host.clientHeight);

    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
}

new ResizeObserver(resize).observe(host);
resize();

function animate() {
    requestAnimationFrame(animate);

    const t = clock.getElapsedTime();
    const wanted = 'cat';

    if (wanted !== activeType) {
        activeType = wanted;
        pet = makePet(activeType);
    }

    const coatColor =
        moodInfo[state.mood]?.color || moodInfo.happy.color;

    pet.userData.coat.color.set(coatColor);

    const bob =
        state.mood === 'sleeping'
            ? Math.sin(t * 1.2) * 0.035
            : Math.sin(t * 2.1) * 0.09;

    pet.position.y = bob;
    pet.rotation.y = Math.sin(t * 0.7) * 0.13;

    if (state.mood === 'scared') {
        pet.position.x = Math.sin(t * 18) * 0.035;
        pet.rotation.z = Math.sin(t * 18) * 0.025;
    } else {
        pet.position.x = 0;

        pet.rotation.z =
            state.mood === 'worried'
                ? Math.sin(t * 2) * 0.035
                : 0;
    }

    renderer.render(scene, camera);
}

animate();
