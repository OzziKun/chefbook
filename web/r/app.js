(function () {
  function extractToken() {
    const hash = window.location.hash || '';
    const search = window.location.search || '';
    const m = (hash + '&' + search).match(/(?:[#?&])(?:r|import)=([A-Za-z0-9\-_]+)/);
    return m ? m[1] : null;
  }

  function decodeBase64UrlJson(token) {
    let b64 = token.replace(/-/g, '+').replace(/_/g, '/');
    while (b64.length % 4 !== 0) b64 += '=';
    const bin = atob(b64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    const text = new TextDecoder('utf-8').decode(bytes);
    return JSON.parse(text);
  }

  function hasCyrillic(str) {
    return /[а-яА-ЯёЁ]/.test(str || '');
  }

  function fmtNum(val) {
    if (!Number.isFinite(val)) return '';
    const rounded = Math.round(val * 100) / 100;
    return Number.isInteger(rounded) ? String(rounded) : String(rounded).replace(/\.0+$/, '');
  }

  function fmtDuration(sec) {
    const m = Math.floor(sec / 60);
    const s = sec % 60;
    return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
  }

  function showError(msg) {
    document.getElementById('loading').classList.add('hidden');
    document.getElementById('error').classList.remove('hidden');
    if (msg) document.getElementById('error-msg').textContent = msg;
  }

  const token = extractToken();
  if (!token) {
    showError('В ссылке отсутствует код рецепта.');
    return;
  }

  let data;
  try {
    data = decodeBase64UrlJson(token);
    if (!data || !data.t) throw new Error('Missing title');
  } catch (err) {
    showError('Не удалось прочитать карточку рецепта.');
    return;
  }

  const isRu = hasCyrillic(data.t) || (navigator.language || '').toLowerCase().startsWith('ru');
  document.documentElement.lang = isRu ? 'ru' : 'en';
  document.title = `${data.t} — ChefBook`;

  const baseServings = Math.max(1, Number(data.s) || 4);
  let currentServings = baseServings;
  let timerInterval = null;

  document.getElementById('loading').classList.add('hidden');
  document.getElementById('recipe').classList.remove('hidden');
  document.getElementById('cta-bar').classList.remove('hidden');

  document.getElementById('recipe-title').textContent = data.t;
  document.getElementById('scaler-label').textContent = isRu ? 'Порции' : 'Servings';
  document.getElementById('ing-heading').textContent = isRu ? 'Ингредиенты' : 'Ingredients';
  document.getElementById('steps-heading').textContent = isRu ? 'Приготовление' : 'Instructions';
  document.getElementById('save-pwa-btn').textContent = isRu ? '📲 Сохранить в ChefBook' : '📲 Save to ChefBook';
  document.getElementById('save-pwa-btn').href = `../#import=${encodeURIComponent(token)}`;
  document.getElementById('get-app-btn').textContent = isRu ? 'Приложение' : 'Get App';
  document.getElementById('made-with').innerHTML = isRu
    ? 'Сделано в <strong>ChefBook</strong> ✨'
    : 'Made with <strong>ChefBook</strong> ✨';

  if (data.img && /^https?:\/\//i.test(data.img)) {
    const imgEl = document.getElementById('cover-img');
    imgEl.src = data.img;
    imgEl.alt = data.t;
    imgEl.classList.remove('hidden');
    imgEl.onerror = () => imgEl.classList.add('hidden');
  }

  const totalMin = (Number(data.p) || 0) + (Number(data.c) || 0);
  const timePill = document.getElementById('time-pill');
  if (totalMin > 0) {
    timePill.textContent = `⏱ ${totalMin} ${isRu ? 'мин' : 'min'}`;
  } else {
    timePill.classList.add('hidden');
  }

  if (data.ch) {
    const byline = document.getElementById('chef-byline');
    byline.textContent = isRu ? `Рецепт от ${data.ch}` : `Shared by ${data.ch}`;
    byline.classList.remove('hidden');
  }

  if (data.d) {
    const desc = document.getElementById('recipe-desc');
    desc.textContent = data.d;
    desc.classList.remove('hidden');
  }

  const servingsPill = document.getElementById('servings-pill');
  const servingsVal = document.getElementById('servings-val');
  const ingList = document.getElementById('ing-list');
  const stepsList = document.getElementById('steps-list');

  function renderIngredients() {
    const factor = currentServings / baseServings;
    servingsVal.textContent = fmtNum(currentServings);
    servingsPill.textContent = `🍽 ${fmtNum(currentServings)} ${isRu ? 'порц.' : 'serv.'}`;
    ingList.innerHTML = '';

    const items = Array.isArray(data.i) ? data.i : [];
    let lastSection = '';
    items.forEach((raw) => {
      if (!Array.isArray(raw) || !raw[0]) return;
      const name = String(raw[0]);
      const amount = Number(raw[1]) || 0;
      const unit = raw[2] ? String(raw[2]) : '';
      const note = raw[3] ? String(raw[3]) : '';
      const section = raw[4] ? String(raw[4]) : '';

      if (section && section !== lastSection) {
        lastSection = section;
        const sec = document.createElement('div');
        sec.className = 'section-title';
        sec.textContent = section;
        ingList.appendChild(sec);
      }

      const row = document.createElement('label');
      row.className = 'ing-row';
      const cb = document.createElement('input');
      cb.type = 'checkbox';
      cb.addEventListener('change', () => row.classList.toggle('checked', cb.checked));

      const main = document.createElement('div');
      main.className = 'ing-main';
      main.textContent = name;
      if (note) {
        const noteEl = document.createElement('span');
        noteEl.className = 'ing-note';
        noteEl.textContent = note;
        main.appendChild(noteEl);
      }

      const qty = document.createElement('span');
      qty.className = 'ing-qty';
      qty.textContent = amount > 0 ? `${fmtNum(amount * factor)} ${unit}`.trim() : unit;

      row.appendChild(cb);
      row.appendChild(main);
      row.appendChild(qty);
      ingList.appendChild(row);
    });
  }

  function startTimer(seconds) {
    if (timerInterval) clearInterval(timerInterval);
    let left = seconds;
    const toast = document.getElementById('timer-toast');
    const lbl = document.getElementById('timer-label');
    toast.classList.remove('hidden');
    lbl.textContent = `⏱ ${fmtDuration(left)}`;
    timerInterval = setInterval(() => {
      left -= 1;
      if (left <= 0) {
        clearInterval(timerInterval);
        lbl.textContent = isRu ? '🔔 Готово!' : '🔔 Done!';
        return;
      }
      lbl.textContent = `⏱ ${fmtDuration(left)}`;
    }, 1000);
  }

  document.getElementById('timer-stop').addEventListener('click', () => {
    if (timerInterval) clearInterval(timerInterval);
    document.getElementById('timer-toast').classList.add('hidden');
  });

  function renderSteps() {
    stepsList.innerHTML = '';
    const steps = Array.isArray(data.st) ? data.st : [];
    let lastSection = '';
    steps.forEach((raw, idx) => {
      if (!Array.isArray(raw) || !raw[0]) return;
      const text = String(raw[0]);
      const timerSec = Number(raw[1]) || 0;
      const tip = raw[2] ? String(raw[2]) : '';
      const section = raw[3] ? String(raw[3]) : '';

      if (section && section !== lastSection) {
        lastSection = section;
        const sec = document.createElement('div');
        sec.className = 'section-title';
        sec.textContent = section;
        stepsList.appendChild(sec);
      }

      const card = document.createElement('div');
      card.className = 'step-card';
      const num = document.createElement('div');
      num.className = 'step-num';
      num.textContent = String(idx + 1);

      const body = document.createElement('div');
      body.className = 'step-body';
      const p = document.createElement('p');
      p.textContent = text;
      body.appendChild(p);

      if (tip) {
        const tipEl = document.createElement('div');
        tipEl.className = 'step-tip';
        tipEl.textContent = `💡 ${tip}`;
        body.appendChild(tipEl);
      }

      if (timerSec > 0) {
        const tBtn = document.createElement('button');
        tBtn.type = 'button';
        tBtn.className = 'timer-chip';
        tBtn.textContent = `⏱ ${fmtDuration(timerSec)}`;
        tBtn.addEventListener('click', () => startTimer(timerSec));
        body.appendChild(tBtn);
      }

      card.appendChild(num);
      card.appendChild(body);
      stepsList.appendChild(card);
    });
  }

  document.getElementById('minus-btn').addEventListener('click', () => {
    if (currentServings > 1) {
      currentServings -= 1;
      renderIngredients();
    }
  });
  document.getElementById('plus-btn').addEventListener('click', () => {
    currentServings = Math.min(200, currentServings + 1);
    renderIngredients();
  });

  document.getElementById('download-card-btn').addEventListener('click', () => {
    const nowIso = new Date().toISOString();
    const chefCard = {
      payloadType: 'recipe_card',
      schemaVersion: 1,
      sharedByChef: data.ch || '',
      sharedAt: nowIso,
      recipe: {
        id: `shared_${Date.now()}`,
        title: data.t,
        description: data.d || '',
        categoryIds: ['cat_mains'],
        tagIds: [],
        photoUrl: data.img || null,
        placeholderColorIndex: 0,
        prepTimeMinutes: Number(data.p) || 0,
        cookTimeMinutes: Number(data.c) || 0,
        servings: baseServings,
        isFavorite: false,
        isPrep: false,
        isImported: true,
        ingredients: (data.i || []).map((r, i) => ({
          id: `ing_${i}`,
          name: r[0] || '',
          amount: Number(r[1]) || 0,
          unit: r[2] || '',
          note: r[3] || null,
          section: r[4] || null,
        })),
        steps: (data.st || []).map((r, i) => ({
          id: `st_${i}`,
          order: i + 1,
          instruction: r[0] || '',
          timerSeconds: Number(r[1]) > 0 ? Number(r[1]) : null,
          tip: r[2] || null,
          section: r[3] || null,
        })),
        createdAt: nowIso,
        updatedAt: nowIso,
      },
    };
    const blob = new Blob([JSON.stringify(chefCard, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${(data.t || 'recipe').replace(/[^\p{L}\p{N}_-]+/gu, '_')}.chefcard`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  });

  renderIngredients();
  renderSteps();
})();
