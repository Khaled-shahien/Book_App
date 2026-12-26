import 'package:flutter/material.dart';

/// Side margins that keep lines readable on a wide screen.
class PageWidth {
  const PageWidth._();

  static const _widest = 760.0;
  static const _margin = 20.0;

  static double marginOf(double width) =>
      width > _widest + 2 * _margin ? (width - _widest) / 2 : _margin;

  static EdgeInsets sides(double width) =>
      EdgeInsets.symmetric(horizontal: marginOf(width));
}
