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
      androidMeta: 'Приложение APK · v2.0.2 · 23.7 МБ',
      androidDesc: 'Полноценное нативное приложение для смартфонов и планшетов Android: быстрая работа офлайн, вход через Google Диск и автообновления внутри приложения.',
      androidBtn: 'Скачать APK',
      androidDriveBtn: 'Открыть на Google Диске',
      androidStepsTitle: 'Как установить APK за 1 минуту',
      androidStep1: 'Нажмите <strong>«Скачать APK»</strong> (если браузер предупредит — подтвердите «Всё равно скачать»).',
      androidStep2: 'Откройте скачанный файл <strong>ChefBook-v2.0.2-arm64.apk</strong> из шторки уведомлений или папки «Загрузки».',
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
      betaTitle: 'Доступ к синхронизации с Google Диском (Android)',
      betaSub: 'Необязательно — само приложение работает сразу и без этого',
      betaDesc: 'Пока ChefBook находится в закрытом бета-тесте, Google разрешает вход через аккаунт и автосинхронизацию рецептов с Google Диском только для одобренных тестировщиков. Оставьте ваш Gmail, чтобы мы включили вам облако.',
      betaTiming: '<strong>Обратите внимание:</strong> Google не позволяет автоматизировать добавление тестировщиков — мы вносим почты в Google Console вручную, поэтому активация занимает немного времени (обычно в течение дня).',
      betaEmailLabel: 'Ваш Google / Gmail адрес',
      betaEmailPlaceholder: 'name@gmail.com',
      betaNameLabel: 'Имя (необязательно)',
      betaNamePlaceholder: 'Как к вам обращаться',
      betaSubmitBtn: 'Запросить доступ к облаку',
      betaSubmittingBtn: 'Отправляем...',
      betaPrivacyHint: 'Используется только для списка тестеров Google, без спама.',
      betaInvalidEmail: 'Пожалуйста, введите корректный адрес электронной почты (например, name@gmail.com).',
      betaSuccess: 'Готово! Ваша почта записана. Как только мы добавим её вручную в список тестировщиков Google (обычно в течение дня), вход в Google Диск заработает.',
      betaDuplicate: 'Эта почта уже есть в списке заявок — повторно отправлять не нужно. Мы скоро добавим её в Google Console.',
      betaError: 'Не удалось отправить заявку. Попробуйте ещё раз чуть позже или просто напишите свой Gmail автору приложения.',
      footerNote: 'ChefBook · Тестовый релиз',
      copyPageLink: 'Скопировать ссылку',
      driveFolder: 'Папка с файлами',
      copiedToast: 'Ссылка скопирована — можно вставить в Safari или отправить другу',
      feedbackTitle: 'Нашли ошибку или есть идея?',
      feedbackSub: 'Напишите прямо сюда — сообщение сразу попадёт к автору ChefBook',
      feedbackTypeBug: '🐞 Ошибка',
      feedbackTypeIdea: '💡 Идея / улучшение',
      feedbackMessageLabel: 'Опишите ошибку или предложение',
      feedbackMessagePlaceholder: 'Например: на каком экране возникла проблема, что нажали, или какую функцию хотелось бы добавить...',
      feedbackContactLabel: 'Контакт для ответа (необязательно)',
      feedbackContactPlaceholder: 'Имя, Telegram или email',
      feedbackSubmitBtn: 'Отправить отзыв',
      feedbackSubmittingBtn: 'Отправляем...',
      feedbackHint: 'Платформа и версия приложения прикрепятся автоматически.',
      feedbackEmpty: 'Пожалуйста, напишите хотя бы пару слов об ошибке или идее.',
      feedbackSuccess: 'Спасибо! Сообщение отправлено — обязательно посмотрим и учтём в следующем обновлении.',
      feedbackError: 'Не удалось отправить сообщение. Попробуйте чуть позже.',
    },
    en: {
      pageTitle: 'ChefBook — Download & Launch Beta',
      eyebrow: 'Beta Testing',
      headline: 'Choose how to launch ChefBook',
      lead: 'A chef recipe book for tech sheets, preps, portion scaling, nutrition calculation, and Google Drive sync. Pick the option that matches your device.',
      inappNotice: 'You opened this page inside an in-app browser. To install on iPhone or download the APK smoothly, open this link in Safari or Chrome.',
      copyLink: 'Copy link',
      recommended: 'Best for your device',
      androidMeta: 'Android APK · v2.0.2 · 23.7 MB',
      androidDesc: 'Full native Android app with fast offline access, Google Drive auto-sync, and built-in update checks.',
      androidBtn: 'Download APK',
      androidDriveBtn: 'Open in Google Drive',
      androidStepsTitle: 'How to install the APK in 1 minute',
      androidStep1: 'Tap <strong>“Download APK”</strong> (confirm “Download anyway” if your browser prompts).',
      androidStep2: 'Open <strong>ChefBook-v2.0.2-arm64.apk</strong> from your notifications or Downloads folder.',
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
      betaTitle: 'Google Drive Sync Access (Android Beta)',
      betaSub: 'Optional — the app and offline recipes work immediately without it',
      betaDesc: 'While ChefBook is in closed beta, Google only allows Google Sign-In and Google Drive auto-sync for approved test accounts. Leave your Gmail below to get added.',
      betaTiming: '<strong>Please note:</strong> Google does not allow automating test-user invites — we add emails to Google Console manually, so activation takes a little time (usually within a day).',
      betaEmailLabel: 'Your Google / Gmail address',
      betaEmailPlaceholder: 'name@gmail.com',
      betaNameLabel: 'Name (optional)',
      betaNamePlaceholder: 'Your name',
      betaSubmitBtn: 'Request Drive sync access',
      betaSubmittingBtn: 'Submitting...',
      betaPrivacyHint: 'Used only for the Google tester allowlist. No spam.',
      betaInvalidEmail: 'Please enter a valid email address (for example, name@gmail.com).',
      betaSuccess: 'Done! Your email is saved. Once we manually add it to Google Console (usually within a day), Google Drive sign-in will work automatically.',
      betaDuplicate: 'This email is already on our list — no need to submit again. We will enable it shortly.',
      betaError: 'Could not submit your request right now. Please try again later or send your Gmail directly to the app author.',
      footerNote: 'ChefBook · Beta Release',
      copyPageLink: 'Copy link',
      driveFolder: 'Release folder',
      copiedToast: 'Link copied — paste into Safari or share with a friend',
      feedbackTitle: 'Found a bug or have an idea?',
      feedbackSub: 'Send it right here — it goes straight to the ChefBook developer',
      feedbackTypeBug: '🐞 Bug',
      feedbackTypeIdea: '💡 Idea / Feature',
      feedbackMessageLabel: 'Describe the issue or suggestion',
      feedbackMessagePlaceholder: 'For example: which screen had the issue, what you tapped, or what feature you would love to see...',
      feedbackContactLabel: 'Contact for reply (optional)',
      feedbackContactPlaceholder: 'Name, Telegram, or email',
      feedbackSubmitBtn: 'Send feedback',
      feedbackSubmittingBtn: 'Sending...',
      feedbackHint: 'Platform and app version are attached automatically.',
      feedbackEmpty: 'Please write at least a few words about the bug or idea.',
      feedbackSuccess: 'Thank you! Your message has been sent — we will review it for the next update.',
      feedbackError: 'Could not send your message right now. Please try again later.',
    },
    tr: {
      pageTitle: 'ChefBook — İndir ve Beta Sürümünü Başlat',
      eyebrow: 'Beta Testi',
      headline: 'ChefBook’u nasıl başlatacağınızı seçin',
      lead: 'Reçeteler, teknik kartlar, ön hazırlıklar, porsiyon ölçekleme, besin değeri hesaplama ve Google Drive senkronizasyonu için şef defteri. Cihazınıza uygun seçeneği belirleyin.',
      inappNotice: 'Bu sayfayı bir mesajlaşma uygulamasının içinde açtınız. iPhone’a eklemek veya APK indirmek için bağlantıyı Safari veya Chrome’da açın.',
      copyLink: 'Bağlantıyı kopyala',
      recommended: 'Cihazınız için önerilen',
      androidMeta: 'Android APK · v2.0.2 · 23.7 MB',
      androidDesc: 'Android telefon ve tabletler için tam yerel uygulama: hızlı çevrimdışı kullanım, Google Drive otomatik senkronizasyonu ve uygulama içi güncelleme kontrolü.',
      androidBtn: 'APK İndir',
      androidDriveBtn: 'Google Drive’da Aç',
      androidStepsTitle: 'APK 1 dakikada nasıl kurulur?',
      androidStep1: '<strong>“APK İndir”</strong> düğmesine dokunun (tarayıcı uyarırsa “Yine de indir” seçeneğini onaylayın).',
      androidStep2: 'İndirilen <strong>ChefBook-v2.0.2-arm64.apk</strong> dosyasını bildirimlerden veya İndirilenler klasöründen açın.',
      androidStep3: 'Android isterse <strong>“Bu kaynaktan yüklemeye izin ver”</strong> seçeneğini açın ve Yükle’ye dokunun.',
      androidExtra: 'Kurulumdan sonra yeni sürümler tarifleriniz silinmeden doğrudan üzerine kurulabilir (<strong>Bulut ve Yedekleme → Güncellemeleri kontrol et</strong>).',
      iosMeta: 'Web Uygulaması (PWA) · App Store gerekmez',
      iosDesc: 'App Store beklemeden Safari’de anında açılır. Ana Ekrana eklediğinizde normal bir uygulama gibi tam ekran ve ikonla çalışır.',
      iosBtn: 'ChefBook’u Aç',
      iosStepsTitle: 'Safari’de Ana Ekrana nasıl eklenir?',
      iosStep1: 'ChefBook’u <strong>Safari</strong>’de açın (Telegram/WhatsApp içinde açıldıysa Paylaş → <strong>Safari’de Aç</strong>’a dokunun).',
      iosStep2: 'Safari’nin alt kısmındaki <strong>Paylaş</strong> düğmesine (yukarı oklu kare) dokunun.',
      iosStep3: '<strong>“Ana Ekrana Ekle”</strong> → <strong>“Ekle”</strong> seçeneğine dokunun. Hazır!',
      iosExtra: 'AltStore / SideStore kullanan ileri düzey test kullanıcıları için <strong>.ipa</strong> derlemesi <a href="https://github.com/OzziKun/chefbook/actions/workflows/ios-build.yml" target="_blank" rel="noopener noreferrer">GitHub Actions</a> üzerinden indirilebilir.',
      webTitle: 'Bilgisayar veya herhangi bir tarayıcı',
      webMeta: 'Windows · macOS · Linux · Kurulum gerektirmez',
      webDesc: 'Arayüzü incelemek, porsiyon hesaplamayı denemek ve internette tarif aramak için Chrome, Safari veya Edge’de doğrudan açın.',
      webBtn: 'Web Sürümünü Başlat',
      testTitle: 'Testte özellikle neleri kontrol edebilirsiniz?',
      testItem1: 'Açılış hızı, kaydırma akıcılığı ve tarif listesinin okunabilirliği',
      testItem2: 'İnternette tarif arama, önizleme ekranı ve bağlantıdan içe aktarma',
      testItem3: 'Teknik kartlar: porsiyon ölçekleme, ön hazırlıklar (PF), besin değerleri ve adım zamanlayıcıları',
      testItem4: 'Yedek dışa/içe aktarma ve Google Drive otomatik senkronizasyonu (Android’de)',
      betaTitle: 'Google Drive Senkronizasyon Erişimi (Android Beta)',
      betaSub: 'İsteğe bağlı — uygulama ve çevrimdışı tarifler bunsuz da hemen çalışır',
      betaDesc: 'ChefBook kapalı beta sürecindeyken Google yalnızca onaylı test hesaplarının Google Drive ile giriş ve otomatik senkronizasyon yapmasına izin verir. Bulut erişimi için Gmail adresinizi aşağıya bırakın.',
      betaTiming: '<strong>Not:</strong> Google test kullanıcılarını otomatik eklemeye izin vermediği için e-postaları Google Console’a manuel ekliyoruz; aktivasyon genellikle gün içinde tamamlanır.',
      betaEmailLabel: 'Google / Gmail adresiniz',
      betaEmailPlaceholder: 'name@gmail.com',
      betaNameLabel: 'Adınız (isteğe bağlı)',
      betaNamePlaceholder: 'Size nasıl hitap edelim?',
      betaSubmitBtn: 'Bulut erişimi iste',
      betaSubmittingBtn: 'Gönderiliyor...',
      betaPrivacyHint: 'Yalnızca Google test listesi için kullanılır, spam gönderilmez.',
      betaInvalidEmail: 'Lütfen geçerli bir e-posta adresi girin (örneğin name@gmail.com).',
      betaSuccess: 'Tamam! E-postanız kaydedildi. Google Console’a manuel olarak eklediğimizde (genellikle gün içinde) Google Drive girişi otomatik olarak çalışacaktır.',
      betaDuplicate: 'Bu e-posta zaten listemizde — tekrar göndermenize gerek yok. Kısa sürede aktif edeceğiz.',
      betaError: 'İstek şu anda gönderilemedi. Lütfen biraz sonra tekrar deneyin veya Gmail adresinizi doğrudan geliştiriciye iletin.',
      footerNote: 'ChefBook · Beta Sürümü',
      copyPageLink: 'Bağlantıyı kopyala',
      driveFolder: 'Dosya klasörü',
      copiedToast: 'Bağlantı kopyalandı — Safari’ye yapıştırabilir veya arkadaşınıza gönderebilirsiniz',
      feedbackTitle: 'Hata mı buldunuz veya bir fikriniz mi var?',
      feedbackSub: 'Buradan yazın — mesajınız doğrudan ChefBook geliştiricisine ulaşır',
      feedbackTypeBug: '🐞 Hata',
      feedbackTypeIdea: '💡 Fikir / Öneri',
      feedbackMessageLabel: 'Hatayı veya önerinizi açıklayın',
      feedbackMessagePlaceholder: 'Örneğin: hangi ekranda sorun oldu, neye dokundunuz veya hangi özelliğin eklenmesini istersiniz...',
      feedbackContactLabel: 'Yanıt için iletişim (isteğe bağlı)',
      feedbackContactPlaceholder: 'Ad, Telegram veya e-posta',
      feedbackSubmitBtn: 'Geri bildirim gönder',
      feedbackSubmittingBtn: 'Gönderiliyor...',
      feedbackHint: 'Platform ve uygulama sürümü otomatik olarak eklenir.',
      feedbackEmpty: 'Lütfen hata veya fikriniz hakkında en az birkaç kelime yazın.',
      feedbackSuccess: 'Teşekkürler! Mesajınız iletildi — bir sonraki güncellemede mutlaka değerlendireceğiz.',
      feedbackError: 'Mesaj şu anda gönderilemedi. Lütfen daha sonra tekrar deneyin.',
    },
  };

  const TESTER_ENDPOINT =
    'https://script.google.com/macros/s/AKfycbw-64xdcklfZaITFhH37zT0UhIIO9sO5z7lOFaAJRgoogb2a054FIS64Fj0OUyoHVrKaw/exec';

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

  let detectedPlatform = 'web';

  function applyPlatformHighlight() {
    const { platform, isInApp } = detectPlatform();
    detectedPlatform = platform;
    const grid = document.getElementById('platforms-grid');
    const targetCard = document.getElementById(`card-${platform}`);

    if (targetCard && grid) {
      targetCard.classList.add('recommended');
      grid.prepend(targetCard);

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

  let currentLang = 'en';

  function setLanguage(lang) {
    currentLang = Object.prototype.hasOwnProperty.call(STRINGS, lang) ? lang : 'en';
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

    document.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
      const key = el.getAttribute('data-i18n-placeholder');
      if (key && dict[key]) el.setAttribute('placeholder', dict[key]);
    });

    document.querySelectorAll('.lang-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.getAttribute('data-lang') === currentLang);
    });

    const appLang = currentLang === 'ru' ? 'ru' : 'en';
    const appHref = `../?lang=${appLang}`;
    document.getElementById('btn-ios-open')?.setAttribute('href', appHref);
    document.getElementById('btn-web-open')?.setAttribute('href', appHref);
    document.querySelector('.brand-chip')?.setAttribute('href', appHref);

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

  function showFormStatus(type, message) {
    const box = document.getElementById('beta-form-status');
    if (!box) return;
    box.className = `form-status visible ${type}`;
    box.textContent = message;
  }

  async function handleBetaFormSubmit(event) {
    event.preventDefault();
    const dict = STRINGS[currentLang];
    const emailInput = document.getElementById('tester-email');
    const nameInput = document.getElementById('tester-name');
    const submitBtn = document.getElementById('beta-submit-btn');
    const submitLabel = submitBtn?.querySelector('span');

    const email = (emailInput?.value || '').trim().toLowerCase();
    const name = (nameInput?.value || '').trim();

    if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      showFormStatus('error', dict.betaInvalidEmail);
      emailInput?.focus();
      return;
    }

    if (submitBtn) submitBtn.disabled = true;
    if (submitLabel) submitLabel.textContent = dict.betaSubmittingBtn;

    try {
      const resp = await fetch(TESTER_ENDPOINT, {
        method: 'POST',
        headers: { 'Content-Type': 'text/plain;charset=utf-8' },
        body: JSON.stringify({
          email,
          name,
          platform: detectedPlatform,
          lang: currentLang,
        }),
      });

      const data = await resp.json().catch(() => null);
      if (resp.ok && data && data.ok) {
        if (data.duplicate) {
          showFormStatus('info', dict.betaDuplicate);
        } else {
          showFormStatus('success', dict.betaSuccess);
          if (emailInput) emailInput.value = '';
          if (nameInput) nameInput.value = '';
        }
      } else {
        showFormStatus('error', dict.betaError);
      }
    } catch (_) {
      showFormStatus('error', dict.betaError);
    } finally {
      if (submitBtn) submitBtn.disabled = false;
      if (submitLabel) submitLabel.textContent = STRINGS[currentLang].betaSubmitBtn;
    }
  }

  let feedbackCategory = 'bug';

  function showFeedbackStatus(type, message) {
    const box = document.getElementById('feedback-form-status');
    if (!box) return;
    box.className = `form-status visible ${type}`;
    box.textContent = message;
  }

  async function handleFeedbackFormSubmit(event) {
    event.preventDefault();
    const dict = STRINGS[currentLang];
    const msgInput = document.getElementById('feedback-message');
    const contactInput = document.getElementById('feedback-contact');
    const submitBtn = document.getElementById('feedback-submit-btn');
    const submitLabel = submitBtn?.querySelector('span');

    const message = (msgInput?.value || '').trim();
    const contact = (contactInput?.value || '').trim();

    if (message.length < 3) {
      showFeedbackStatus('error', dict.feedbackEmpty);
      msgInput?.focus();
      return;
    }

    if (submitBtn) submitBtn.disabled = true;
    if (submitLabel) submitLabel.textContent = dict.feedbackSubmittingBtn;

    const params = new URLSearchParams(window.location.search);
    const appVersion =
      params.get('v') ||
      document.getElementById('app-version')?.textContent?.trim() ||
      'v2.0.2';
    const platform = params.get('p') || detectedPlatform;

    try {
      const resp = await fetch(TESTER_ENDPOINT, {
        method: 'POST',
        headers: { 'Content-Type': 'text/plain;charset=utf-8' },
        body: JSON.stringify({
          type: 'feedback',
          category: feedbackCategory,
          message,
          contact,
          platform,
          version: appVersion,
          lang: currentLang,
        }),
      });

      const data = await resp.json().catch(() => null);
      if (resp.ok && data && data.ok) {
        showFeedbackStatus('success', dict.feedbackSuccess);
        if (msgInput) msgInput.value = '';
      } else {
        showFeedbackStatus('error', dict.feedbackError);
      }
    } catch (_) {
      showFeedbackStatus('error', dict.feedbackError);
    } finally {
      if (submitBtn) submitBtn.disabled = false;
      if (submitLabel) submitLabel.textContent = STRINGS[currentLang].feedbackSubmitBtn;
    }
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

    let saved = null;
    try {
      saved = localStorage.getItem('chefbook_start_lang');
    } catch (_) {}
    const browserLang = (navigator.language || 'en').toLowerCase().split('-')[0];
    const ruFamily = ['ru', 'uk', 'be', 'kk'];
    const autoLang =
      browserLang === 'tr' ? 'tr' : ruFamily.includes(browserLang) ? 'ru' : 'en';
    const initialLang = Object.prototype.hasOwnProperty.call(STRINGS, saved)
      ? saved
      : autoLang;
    setLanguage(initialLang);

    document.getElementById('lang-ru')?.addEventListener('click', () => setLanguage('ru'));
    document.getElementById('lang-en')?.addEventListener('click', () => setLanguage('en'));
    document.getElementById('lang-tr')?.addEventListener('click', () => setLanguage('tr'));
    document.getElementById('btn-copy-page')?.addEventListener('click', copyCurrentLink);
    document.getElementById('inapp-copy-btn')?.addEventListener('click', copyCurrentLink);
    document.getElementById('beta-email-form')?.addEventListener('submit', handleBetaFormSubmit);
    document.getElementById('feedback-form')?.addEventListener('submit', handleFeedbackFormSubmit);

    document.querySelectorAll('.feedback-type-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        feedbackCategory = btn.getAttribute('data-fb-type') === 'idea' ? 'idea' : 'bug';
        document.querySelectorAll('.feedback-type-btn').forEach((other) => {
          other.classList.toggle('active', other === btn);
        });
      });
    });

    if (window.location.hash === '#feedback') {
      document.getElementById('feedback')?.scrollIntoView({ behavior: 'smooth' });
    }
  });
})();
