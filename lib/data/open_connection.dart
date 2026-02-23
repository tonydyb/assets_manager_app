import 'package:drift/drift.dart';

import 'open_connection_stub.dart'
    if (dart.library.io) 'open_connection_io.dart'
    if (dart.library.html) 'open_connection_web.dart';

QueryExecutor openConnection() => openConnectionImpl();
