class AppStrings {
  AppStrings._();

  static const appName = 'Kuaför';
  static const tagline = 'Butik Berber Deneyimi';

  // Navigation
  static const catalog = 'Katalog';
  static const appointment = 'Randevu';
  static const dashboard = 'Yönetim Paneli';

  // Catalog
  static const allCategories = 'Tümü';
  static const categoryClassic = 'Klasik';
  static const categoryFade = 'Fade';
  static const categoryBeard = 'Sakal';
  static const categorySpecial = 'Özel';
  static const categoryProduct = 'Ürünler';
  static const bookNow = 'Hemen Randevu Al';
  static const wantThisStyle = 'Bu Saç Modelini İstiyorum';
  static const priceList = 'Fiyat Listesi';
  static const ourProducts = 'Ürünlerimiz';

  // Booking
  static const selectService = 'Hizmet Seç';
  static const selectDate = 'Tarih Seç';
  static const selectTime = 'Saat Seç';
  static const yourInfo = 'Bilgileriniz';
  static const confirm = 'Onayla';
  static const name = 'Ad Soyad';
  static const phone = 'Cep telefonu';
  static const phoneInvalid =
      'Geçerli bir cep telefonu yazın (05xx xxx xx xx).';
  static const bookAppointment = 'Randevu Al';
  static const bookingSuccess = 'Randevunuz Alındı!';
  static const bookingSuccessDesc = 'Randevunuz başarıyla oluşturuldu.';
  static const goToHome = 'Ana Sayfaya Dön';
  static const duration = 'Süre';
  static const price = 'Ücret';
  static const minutes = 'dk';

  static const slotsFailed =
      'Saatler yüklenemedi. Bağlantınızı kontrol edip tekrar deneyin.';
  static const servicesFailed = 'Hizmetler yüklenemedi.';
  static const noBookableServices = 'Bu salonda henüz randevu alınacak hizmet yok.';
  static const nameRequired = 'Lütfen adınızı girin';
  static const proceed = 'Devam Et';
  static const style = 'Model';
  static String styleNote(String name) => 'İstenen model: $name';
  static const pickStyleFirst = 'Önce katalogdan bir model seçin.';
  static const backToSalon = 'Salon Sayfasına Dön';

  // Salon bulma
  static const findBarber = 'Berber Bul';
  static const barberLogin = 'Berber girişi';
  static const searchSalonHint = 'Salon, il veya ilçe ara';
  static const search = 'Ara';
  static const showNearest = 'Konumumu Kullan';
  static const refreshLocation = 'Konumumu Yenile';
  static const findFreeNow = 'Hemen Boş Berber Bul';
  static const findFreeNowHint =
      'Yakınındaki berberlerin ilk boş saatine bak, tek dokunuşla randevu al.';
  static const sortNearest = 'En yakın';
  static const sortSoonest = 'En erken boş';
  static const onlyToday = 'Bugün boş';
  static const noSalonsToday = 'Bugün boş saati olan salon yok.';
  static const showAllDays = 'Tüm günleri göster';
  static const noFreeSlots = '3 gün içinde boş saat yok';
  static String freeAt(String when) => '$when boş';
  static String freeNow(String time) => 'Hemen: $time';
  static String freeSlotsToday(int count) => 'Bugün $count boş saat';
  static const bookSalon = 'Randevu Al';
  static const directions = 'Yol Tarifi';
  static const directionsFailed = 'Harita açılamadı.';
  static const noOnlineBooking = 'Online randevu yok';
  static const callSalon = 'Ara';
  static const callFailed = 'Arama başlatılamadı.';
  static const osmAttribution = '© OpenStreetMap katkıcıları';

  // Salonunu ekle
  static const addYourSalon = 'Salonunu ekle';
  static const signUp = 'Hesap Oluştur';
  static const signUpTitle = 'Berber hesabı oluştur';
  static const signUpHint =
      'Salonunu ücretsiz ekle, müşterilerin boş saatini görüp randevu alsın.';
  static const passwordRepeat = 'Şifre (tekrar)';
  static const passwordTooShort = 'Şifre en az 8 karakter olmalı';
  static const passwordMismatch = 'Şifreler aynı değil';
  static const signUpFailed = 'Hesap oluşturulamadı. Bu e-posta kayıtlı olabilir.';
  static const confirmEmail =
      'E-postana bir onay bağlantısı gönderdik. Bağlantıya tıkla, sonra giriş yap.';
  static const haveAccount = 'Hesabın var mı? Giriş yap';
  static const noAccount = 'Hesabın yok mu? Salonunu ekle';
  static const setupTitle = 'Salonunu kur';
  static const setupHint =
      'Salonun önce taslak olarak açılır. Hizmetlerini ekleyip yayına başvurduğunda '
      'onaydan sonra müşteriler görür.';
  static const salonName = 'Salon adı';
  static const ownerName = 'Adın (usta)';
  static const city = 'İl';
  static const district = 'İlçe';
  static const address = 'Adres';
  static const salonPhone = 'Salon telefonu';
  static const workStart = 'Açılış';
  static const workEnd = 'Kapanış';
  static const salonLocation = 'Salon konumu';
  static const useCurrentLocation = 'Salondayım, konumumu kullan';
  static const locationSet = 'Konum kayıtlı';
  static const locationMissing = 'Konum yok: müşteriler uzaklığı göremez.';
  static const locationSaved = 'Konum alındı. Kaydetmeyi unutma.';
  static const createSalon = 'Salonu Kur';
  static const salonCreated = 'Salonun kuruldu. Şimdi hizmetlerini ekle.';
  static const salonAlreadyHas = 'Bu hesabın zaten bir salonu var.';
  static const goToPanel = 'Yönetim paneline git';
  static const salonSection = 'Salon';
  static const salonSaved = 'Salon bilgileri kaydedildi.';
  static const salonLoadFailed = 'Salon bilgileri yüklenemedi.';
  static const adminSaveFailed = 'Kaydedilemedi. Tekrar deneyin.';
  static const statusDraft = 'Taslak: müşteriler göremez';
  static const statusPending = 'Onay bekliyor';
  static const statusPublished = 'Yayında';
  static const requestPublish = 'Yayına almak için başvur';
  static const publishNeeds =
      'Gerekenler: en az bir hizmet, aktif usta ve salon konumu.';
  static const publishRequested =
      'Başvurun alındı. Onaylanınca salonun listede görünecek.';
  static const salonAlreadyPublished = 'Salonun zaten yayında.';
  static const noSalonYet = 'Bu hesaba bağlı bir salon yok.';
  static const setupSalon = 'Salonunu kur';
  static const noSalons = 'Henüz yayında salon yok.';
  static const noSalonsMatch = 'Aramanıza uyan salon yok.';
  static const salonsFailed =
      'Salonlar yüklenemedi. Bağlantınızı kontrol edip tekrar deneyin.';
  static const salonNotFound = 'Salon bulunamadı veya yayında değil.';
  static const locationDenied =
      'Konum izni verilmedi. İl veya ilçe yazarak arayabilirsiniz.';
  static const locationFailed =
      'Konum alınamadı. İl veya ilçe yazarak arayabilirsiniz.';
  static const locationServiceOff =
      'Telefonun konum servisi kapalı. Açıp tekrar deneyin veya il / ilçe yazın.';
  static const locationDeniedForever =
      'Konum izni kapalı. Ayarlar → Uygulamalar → Kuaför → İzinler bölümünden '
      'açabilir veya il / ilçe yazarak arayabilirsiniz.';
  static const locationUnsupported =
      'Bu cihazda konum alınamıyor. İl veya ilçe yazarak arayabilirsiniz.';

  // Dashboard
  static const todaysAppointments = 'Günün Randevuları';
  static const noAppointments = 'Bugün randevu bulunmuyor';
  static const markCompleted = 'Tamamlandı';
  static const markCancelled = 'İptal';
  static const blockSlot = '+ 30dk Dolu İşaretle';
  static const master = 'Usta';
  static const apprentice = 'Çırak';

  // Auth
  static const staffLogin = 'Personel Girişi';
  static const staffLoginHint = 'Yönetim paneline erişmek için giriş yapın';
  static const email = 'E-posta';
  static const password = 'Şifre';
  static const login = 'Giriş Yap';
  static const logout = 'Çıkış Yap';
  static const invalidEmail = 'Geçerli bir e-posta girin';
  static const passwordRequired = 'Şifre gerekli';
  static const loginFailed = 'E-posta veya şifre hatalı.';
  static const notAuthorized =
      'Bu hesap bir personel kaydına bağlı değil. Yöneticinize başvurun.';
  static const noStaffAvailable = 'Şu anda randevu verebilecek personel yok.';

  // Admin
  static const adminPanel = 'Yönetim';
  static const adminHome = 'Panel';
  static const backToDashboard = 'Günlük akışa dön';
  static const adminDenied = 'Bu bölüm için yönetici yetkiniz yok.';
  static const adminCheckFailed =
      'Yetki kontrol edilemedi. Bağlantınızı ve veritabanı kurulumunu '
      '(005_admin.sql) kontrol edin.';
  static const adminWriteRejected =
      'İşlem uygulanmadı. Yetkiniz olmayabilir veya kayıt artık yok.';
  static const adminInvalidData =
      'Veritabanı bu değerleri kabul etmedi. Alanları kontrol edin.';
  static const adminRequestFailed =
      'İşlem tamamlanamadı. Bağlantınızı kontrol edip tekrar deneyin.';
  static const adminReloadFailed =
      'Liste yenilenemedi; ekrandaki bilgiler güncel olmayabilir.';
  static const adminBusy = 'Önceki işlem sürüyor, lütfen bekleyin.';
  static const save = 'Kaydet';
  static const cancel = 'Vazgeç';
  static const active = 'Aktif';
  static const inactive = 'Pasif';
  static const moveUp = 'Yukarı taşı';
  static const moveDown = 'Aşağı taşı';

  // Admin · Hizmetler
  static const services = 'Hizmetler';
  static const addService = 'Hizmet Ekle';
  static const editService = 'Hizmeti Düzenle';
  static const noServices = 'Henüz hizmet yok';
  static const serviceName = 'Hizmet adı';
  static const serviceDescription = 'Açıklama (isteğe bağlı)';
  static const totalDuration = 'Toplam süre';
  static const apprenticeDuration = 'Çırak süresi';
  static const apprenticeDurationNote =
      'Önce çırak bu süre kadar çalışır, kalan süre ustanındır.';
  static const priceChangeNote =
      'Fiyat değişikliği alınmış randevuların tutarını etkilemez.';

  // Admin · Personel
  static const staffSection = 'Personel';
  static const addStaff = 'Personel Ekle';
  static const editStaff = 'Personeli Düzenle';
  static const noStaff = 'Henüz personel yok';
  static const staffNotFound = 'Personel bulunamadı.';
  static const backToStaff = 'Personel listesine dön';
  static const workingHours = 'Mesai';
  static const workingStart = 'Mesai başlangıcı';
  static const workingEnd = 'Mesai bitişi';
  static const timeHint = 'ör. 09:00';
  static const takesBookings = 'Randevu alıyor';
  static const takesNoBookings = 'Randevu almıyor';
  static const noActiveMaster = 'Aktif usta yok: müşteriler randevu alamaz.';
  static const accountNote =
      'Giriş hesabı ve yönetici yetkisi panelden verilmez; Supabase '
      'panelinden ayarlanır.';
  static const scheduleChangeNote =
      'Mesai değişikliği alınmış randevuları iptal etmez veya taşımaz.';
  static const deactivate = 'Pasife Al';
  static String deactivateTitle(String name) => '$name pasife alınsın mı?';
  static const upcomingChecking = 'İleri tarihli randevular kontrol ediliyor…';
  static const upcomingUnknown = 'İleri tarihli randevu sayısı alınamadı.';
  static String upcomingCount(int count) => count == 0
      ? 'İleri tarihli randevusu yok.'
      : 'İleri tarihli $count randevusu var.';
  static const noAutoCancel = 'Randevular otomatik iptal edilmez.';
  static const bookingHandover =
      'Şu an randevuları bu kişi alıyor. Pasife alınırsa aynı roldeki sıradaki '
      'aktif kişi alır; yoksa o rolün hizmetlerine randevu alınamaz.';

  // Admin · Molalar
  static const breaks = 'Molalar';
  static const addBreak = 'Mola Ekle';
  static const editBreak = 'Molayı Düzenle';
  static const noBreaks = 'Kayıtlı mola yok';
  static const weekly = 'Haftalık';
  static const oneTime = 'Tek seferlik';
  static const every = 'Her';
  static const past = 'geçmiş';
  static const breakDate = 'Tarih';
  static const dateHint = 'GG.AA.YYYY';
  static const breakStart = 'Başlangıç';
  static const breakEnd = 'Bitiş';
  static const breakLabel = 'Açıklama';
  static const defaultBreakLabel = 'Mola';
  static const dayOffNote =
      'İzin günü için mesainin tamamını girin. Mola, alınmış randevuları '
      'iptal etmez.';
  static const delete = 'Sil';
  static const deleteBreakTitle = 'Mola silinsin mi?';

  /// Pazartesi'den başlar (`DateTime.weekday - 1`).
  static const dayNames = [
    'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar',
  ];
  static const shortDayNames = [
    'Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz',
  ];

  // Admin · Katalog
  static const addCatalogItem = 'Kayıt Ekle';
  static const editCatalogItem = 'Kaydı Düzenle';
  static const noCatalogItems = 'Bu kategoride kayıt yok';
  static const catalogTitle = 'Başlık';
  static const optionalPrice = 'Ücret (isteğe bağlı)';
  static const imageUrl = 'Görsel adresi (isteğe bağlı)';
  static const imageUrlNote =
      'Görseli Supabase → Storage → catalog-images içinde salonunuzun '
      'klasörüne yükleyip herkese açık adresini yapıştırın.';
  static const visible = 'Görünür';
  static const hidden = 'Gizli';
  static const noPrice = 'Fiyat yok';
  static const noImage = 'Görsel yok';
  static String deleteCatalogItemTitle(String title) => '$title silinsin mi?';
  static const deleteCatalogItemNote =
      'Kayıt kalıcı olarak silinir. catalog-images içindeki görsel dosyası da '
      'başka kayıt kullanmıyorsa silinir. Yalnızca gizlemek için "Görünür" '
      'anahtarını kapatın.';
  static const imageCleanupFailed =
      'Kayıt silindi, görsel dosyası silinemedi. Supabase Storage\'dan '
      'kontrol edin.';

  // Errors
  static const errorLoading = 'Yüklenirken hata oluştu';
  static const errorBooking = 'Randevu alınırken hata oluştu';
  static const slotUnavailable = 'Bu saat doldu, lütfen başka saat seçin';
  static const retry = 'Tekrar Dene';
}
