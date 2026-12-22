import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Whether an upload failed only because there is no connection.
bool isOffline(Object error) =>
    error is TimeoutException ||
    error is FirebaseException &&
        (error.code == 'unavailable' || error.code == 'deadline-exceeded');
