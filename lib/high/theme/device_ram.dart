// 2.0.2: total RAM of the phone, used only to pick the default Look (Flat on phones with 2 GB of RAM or less).
export 'device_ram_stub.dart' if (dart.library.io) 'device_ram_io.dart';
