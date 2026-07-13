import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Global key for the drawer-owning Scaffold, so nested screens (which sit
/// inside PersistentTabView's own internal Scaffold) can reliably open the
/// drawer without depending on Scaffold.of(context) ancestor lookup.
final scaffoldKeyProvider = Provider<GlobalKey<ScaffoldState>>((ref) {
  return GlobalKey<ScaffoldState>();
});
