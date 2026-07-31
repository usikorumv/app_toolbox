import 'package:app_toolbox/src/app_toolbox_registry.dart';
import 'package:flutter/foundation.dart';

class AppToolboxController extends ChangeNotifier {
  AppToolboxController({this.registry = const AppToolboxRegistry()});

  final AppToolboxRegistry registry;
  bool _isOpen = false;

  bool get isOpen => _isOpen;

  void open() {
    if (_isOpen) {
      return;
    }
    _isOpen = true;
    notifyListeners();
  }

  void close() {
    if (!_isOpen) {
      return;
    }
    _isOpen = false;
    notifyListeners();
  }

  void toggle() {
    _isOpen ? close() : open();
  }
}
