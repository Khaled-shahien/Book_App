import 'package:flutter/material.dart';
import 'package:get/get.dart';

enum AppTab {
  discover('Discover', Icons.explore_outlined, Icons.explore_rounded),
  browse('Find', Icons.search_rounded, Icons.search_rounded),
  library('My books', Icons.book_outlined, Icons.book_rounded),
  account('Account', Icons.person_outline_rounded, Icons.person_rounded);

  const AppTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class NavController extends GetxController {
  final _tab = AppTab.discover.obs;

  AppTab get tab => _tab.value;

  void open(AppTab tab) => _tab.value = tab;
}
