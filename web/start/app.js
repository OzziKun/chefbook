(() => {
  'use strict';

  const STRINGS = {
    ru: {
      pageTitle: 'ChefBook — Скачать и запустить для теста',
      eyebrow: 'Бета-тестирование',
      headline: 'Выберите, как запустить ChefBook',
      lead: 'Книга рецептов, техкарт и заготовок с пересчётом порций, КБЖУ и синхронизацией через Google Диск. Подберите удобный способ для вашего устройства.',
      inappNotice: 'Вы открыли страницу внутри мессенджера. Для установки на iPhone или скачивания APK откройте эту ссылку в Safari или Chrome.',
      copyLink: 'Скопировать ссылку',
      recommended: 'Для вашего устройства',
      androidMeta: 'Приложение APK · v1.2.4 · 22.9 МБ',
      androidDesc: 'Полноценное нативное приложение для смартфонов и планшетов Android: быстрая работа офлайн, вход через Google Диск и автообновления внутри приложения.',
      androidBtn: 'Скачать APK',
      androidDriveBtn: 'Открыть на Google Диске',
      androidStepsTitle: 'Как установить APK за 1 минуту',
      androidStep1: 'Нажмите <strong>«Скачать APK»</strong> (если браузер предупредит — подтвердите «Всё равно скачать»).',
      androidStep2: 'Откройте скачанный файл <strong>ChefBook-v1.2.4-arm64.apk</strong> из шторки уведомлений или папки «Загрузки».',
      androidStep3: 'Если Android попросит — включите <strong>«Разрешить установку из этого источника»</strong> и нажмите «Установить».',
      androidExtra: 'После установки новые версии можно обновлять прямо поверх старой без потери рецептов (через <strong>Облако и бэкап → Проверить обновления</strong>).',
      iosMeta: 'Веб-приложение (PWA) · Без App Store',
      iosDesc: 'Открывается сразу в Safari без ожидания App Store. Если добавить на экран «Домой», работает на весь экран как обычное приложение с иконкой.',
      iosBtn: 'Открыть ChefBook',
      iosStepsTitle: 'Как добавить иконку на экран «Домой» в Safari',
      iosStep1: 'Откройте ChefBook именно в <strong>Safari</strong> (если ссылка открылась в Telegram/WhatsApp, нажмите «Поделиться» → <strong>Открыть в Safari</strong>).',
      iosStep2: 'Внизу экрана Safari нажмите кнопку <strong>«Поделиться»</strong> (квадрат со стрелкой вверх).',
      iosStep3: 'Выберите <strong>«На экран „Домой“»</strong> → <strong>«Добавить»</strong>. Готово!',
      iosExtra: 'Для продвинутых тестировщиков с AltStore / SideStore также доступна сборка <strong>.ipa</strong> в <a href="https://github.com/OzziKun/chefbook/actions/workflows/ios-build.yml" target="_blank" rel="noopener noreferrer">GitHub Actions</a>.',
      webTitle: 'Компьютер или любой браузер',
      webMeta: 'Windows · macOS · Linux · Без установки',
      webDesc: 'Запустите прямо в Chrome, Safari, Edge или Яндекс Браузере, чтобы быстро посмотреть интерфейс, покрутить пересчёт порций и проверить поиск рецептов.',
      webBtn: 'Запустить веб-версию',
      testTitle: 'Что особенно интересно проверить в тесте',
      testItem1: 'Скорость запуска, плавность прокрутки и удобство списка рецептов',
      testItem2: 'Поиск блюд в интернете, предпросмотр и импорт по ссылке',
      testItem3: 'ТТК: пересчёт порций, заготовки (ПФ), КБЖУ и пошаговый режим с таймерами',
      testItem4: 'Сохранение/восстановление базы и синхронизацию с Google Диском (на Android)',
      footerNote: 'ChefBook · Тестовый релиз',
      copyPageLink: 'Скопировать ссылку',
      driveFolder: 'Папка с файлами',
      copiedToast: 'Ссылка скопирована — можно вставить в Safari или отправить другу',
    },
    en: {
      pageTitle: 'ChefBook — Download & Launch Beta',
      eyebrow: 'Beta Testing',
      headline: 'Choose how to launch ChefBook',
      lead: 'A chef recipe book for tech sheets, preps, portion scaling, nutrition calculation, and Google Drive sync. Pick the option that matches your device.',
      inappNotice: 'You opened this page inside an in-app browser. To install on iPhone or download the APK smoothly, open this link in Safari or Chrome.',
      copyLink: 'Copy link',
      recommended: 'Best for your device',
      androidMeta: 'Android APK · v1.2.4 · 22.9 MB',
      androidDesc: 'Full native Android app with fast offline access, Google Drive auto-sync, and built-in update checks.',
      androidBtn: 'Download APK',
      androidDriveBtn: 'Open in Google Drive',
      androidStepsTitle: 'How to install the APK in 1 minute',
      androidStep1: 'Tap <strong>“Download APK”</strong> (confirm “Download anyway” if your browser prompts).',
      androidStep2: 'Open <strong>ChefBook-v1.2.4-arm64.apk</strong> from your notifications or Downloads folder.',
      androidStep3: 'If prompted, enable <strong>“Allow installs from this source”</strong> and tap Install.',
      androidExtra: 'Future updates install right on top without losing recipes (via <strong>Cloud & Backup → Check for updates</strong>).',
      iosMeta: 'Web App (PWA) · No App Store needed',
      iosDesc: 'Launches instantly in Safari without waiting for App Store review. Add it to your Home Screen for a full-screen native-like experience.',
      iosBtn: 'Open ChefBook',
      iosStepsTitle: 'How to add to Home Screen in Safari',
      iosStep1: 'Open ChefBook in <strong>Safari</strong> (if opened inside Telegram/WhatsApp, tap Share → <strong>Open in Safari</strong>).',
      iosStep2: 'Tap the <strong>Share</strong> button at the bottom of Safari.',
      iosStep3: 'Choose <strong>“Add to Home Screen”</strong> → <strong>“Add”</strong>. Done!',
      iosExtra: 'Advanced testers using AltStore / SideStore can also grab the <strong>.ipa</strong> build from <a href="https://github.com/OzziKun/chefbook/actions/workflows/ios-build.yml" target="_blank" rel="noopener noreferrer">GitHub Actions</a>.',
      webTitle: 'Desktop or any browser',
      webMeta: 'Windows · macOS · Linux · Instant launch',
      webDesc: 'Open directly in Chrome, Safari, or Edge to explore the interface, test recipe scaling, and try live web recipe search with zero installation.',
      webBtn: 'Launch Web App',
      testTitle: 'What to test & share feedback on',
      testItem1: 'Startup speed, scroll smoothness, and recipe list readability',
      testItem2: 'Online recipe search, preview screen, and URL import',
      testItem3: 'Portion scaling, nested preps, nutrition calculation, and cook-mode timers',
      testItem4: 'Backup export/import and Google Drive auto-sync (on Android)',
      footerNote: 'ChefBook · Beta Release',
      copyPageLink: 'Copy link',
      driveFolder: 'Release folder',
      copiedToast: 'Link copied — paste into Safari or share with a friend',
    },
  };

  function detectPlatform() {
    const ua = navigator.userAgent || '';
    const isAndroid = /Android/i.test(ua);
    const isIOS =
      /iPhone|iPad|iPod/i.test(ua) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    const isInApp =
      /Telegram|FBAN|FBAV|Instagram|WhatsApp|VKAndroid|Line\/|Snapchat|MicroMessenger/i.test(ua) ||
      (isIOS && /AppleWebKit/i.test(ua) && !/Safari/i.test(ua));

    return {
      platform: isAndroid ? 'android' : isIOS ? 'ios' : 'web',
      isInApp,
    };
  }

  function applyPlatformHighlight() {
    const { platform, isInApp } = detectPlatform();
    const grid = document.getElementById('platforms-grid');
    const targetCard = document.getElementById(`card-${platform}`);

    if (targetCard && grid) {
      targetCard.classList.add('recommended');
      // Move the matching device card to the top so testers see their button immediately
      grid.prepend(targetCard);

      // Promote Web CTA to primary style when opened on Desktop
      if (platform === 'web') {
        const webBtn = document.getElementById('btn-web-open');
        const androidBtn = document.getElementById('btn-android-download');
        if (webBtn) {
          webBtn.classList.remove('btn-secondary');
          webBtn.classList.add('btn-primary');
        }
        if (androidBtn) {
          androidBtn.classList.remove('btn-primary');
          androidBtn.classList.add('btn-secondary');
        }
      }

      // Auto-open the install guide on iOS so Home Screen steps are immediately visible
      if (platform === 'ios') {
        const iosDetails = document.getElementById('details-ios');
        if (iosDetails) iosDetails.open = true;
      }
    }

    if (isInApp) {
      const banner = document.getElementById('inapp-banner');
      if (banner) banner.classList.add('visible');
    }
  }

  let currentLang = 'ru';

  function setLanguage(lang) {
    currentLang = lang === 'en' ? 'en' : 'ru';
    const dict = STRINGS[currentLang];
    document.documentElement.lang = currentLang;
    document.title = dict.pageTitle;

    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const key = el.getAttribute('data-i18n');
      if (key && dict[key]) el.textContent = dict[key];
    });

    document.querySelectorAll('[data-i18n-html]').forEach((el) => {
      const key = el.getAttribute('data-i18n-html');
      if (key && dict[key]) el.innerHTML = dict[key];
    });

    document.querySelectorAll('.lang-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.getAttribute('data-lang') === currentLang);
    });

    try {
      localStorage.setItem('chefbook_start_lang', currentLang);
    } catch (_) {}
  }

  let toastTimer = null;
  function showToast(message) {
    const toast = document.getElementById('toast');
    if (!toast) return;
    toast.textContent = message;
    toast.classList.add('visible');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.remove('visible'), 2600);
  }

  async function copyCurrentLink() {
    const url = window.location.href;
    try {
      await navigator.clipboard.writeText(url);
      showToast(STRINGS[currentLang].copiedToast);
    } catch (_) {
      const input = document.createElement('input');
      input.value = url;
      document.body.appendChild(input);
      input.select();
      document.execCommand('copy');
      input.remove();
      showToast(STRINGS[currentLang].copiedToast);
    }
  }

  document.addEventListener('DOMContentLoaded', () => {
    applyPlatformHighlight();

    // Pick initial language: saved preference > browser language (default RU)
    let saved = null;
    try {
      saved = localStorage.getItem('chefbook_start_lang');
    } catch (_) {}
    const initialLang = saved === 'en' ? 'en' : 'ru';
    setLanguage(initialLang);

    document.getElementById('lang-ru')?.addEventListener('click', () => setLanguage('ru'));
    document.getElementById('lang-en')?.addEventListener('click', () => setLanguage('en'));
    document.getElementById('btn-copy-page')?.addEventListener('click', copyCurrentLink);
    document.getElementById('inapp-copy-btn')?.addEventListener('click', copyCurrentLink);
  });
})();
