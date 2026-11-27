/// Platforma göre konum servisi: tarayıcıda `navigator.geolocation`,
/// telefonda `geolocator`, diğerlerinde "desteklenmiyor".
library;

export 'location_service_stub.dart'
    if (dart.library.js_interop) 'location_service_web.dart'
    if (dart.library.io) 'location_service_io.dart';
