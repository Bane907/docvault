#!/usr/bin/env bash
set -e
flutter create --platforms=android --org com.docvault --project-name docvault .
rm -f test/widget_test.dart
flutter pub get
