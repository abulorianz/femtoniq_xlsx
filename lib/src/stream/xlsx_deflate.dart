/// Raw deflate, a piece at a time where the platform can.
library;

export 'xlsx_deflate_buffered.dart'
    if (dart.library.io) 'xlsx_deflate_native.dart';
