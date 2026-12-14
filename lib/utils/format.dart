import 'package:flutter/material.dart';

enum DocCategory { all, pdf, image, word, excel, powerpoint, other }

extension DocCategoryX on DocCategory {
  String get label => switch (this) {
        DocCategory.all => 'All Documents',
        DocCategory.pdf => 'PDFs',
        DocCategory.image => 'Images',
        DocCategory.word => 'Word Documents',
        DocCategory.excel => 'Excel Files',
        DocCategory.powerpoint => 'PowerPoint',
        DocCategory.other => 'Other Files',
      };
  IconData get icon => switch (this) {
        DocCategory.all => Icons.folder_rounded,
        DocCategory.pdf => Icons.picture_as_pdf_rounded,
        DocCategory.image => Icons.image_rounded,
        DocCategory.word => Icons.description_rounded,
        DocCategory.excel => Icons.table_chart_rounded,
        DocCategory.powerpoint => Icons.slideshow_rounded,
        DocCategory.other => Icons.insert_drive_file_rounded,
      };
  Color get color => switch (this) {
        DocCategory.all => const Color(0xFF3F5EFB),
        DocCategory.pdf => const Color(0xFFE53935),
        DocCategory.image => const Color(0xFF8E24AA),
        DocCategory.word => const Color(0xFF1E88E5),
        DocCategory.excel => const Color(0xFF43A047),
        DocCategory.powerpoint => const Color(0xFFFB8C00),
        DocCategory.other => const Color(0xFF607D8B),
      };
}

const kImageExt = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'};
const kTextExt = {'txt', 'csv', 'md', 'json', 'xml'};
const kAllowedExt = {
  'pdf', 'doc', 'docx', 'xls', 'xlsx', 'csv', 'ppt', 'pptx', 'txt', 'rtf',
  'odt', 'ods', 'odp', 'md', 'json', 'xml', 'zip', ...kImageExt,
};
const kMaxBytes = 100 * 1024 * 1024;

String extOf(String name) {
  final i = name.lastIndexOf('.');
  return (i < 0 || i == name.length - 1) ? '' : name.substring(i + 1).toLowerCase();
}

DocCategory categoryOf(String ext) {
  if (ext == 'pdf') return DocCategory.pdf;
  if (kImageExt.contains(ext)) return DocCategory.image;
  if (const {'doc', 'docx', 'rtf', 'odt'}.contains(ext)) return DocCategory.word;
  if (const {'xls', 'xlsx', 'csv', 'ods'}.contains(ext)) return DocCategory.excel;
  if (const {'ppt', 'pptx', 'odp'}.contains(ext)) return DocCategory.powerpoint;
  return DocCategory.other;
}

/// Formats that DocVault renders itself. Everything else is offered via "Open with".
bool inAppPreviewable(String ext) =>
    ext == 'pdf' || kImageExt.contains(ext) && ext != 'heic' || kTextExt.contains(ext);

String mimeOf(String ext) => switch (ext) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'doc' => 'application/msword',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt' => 'application/vnd.ms-powerpoint',
      'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'csv' => 'text/csv',
      'txt' || 'md' => 'text/plain',
      'json' => 'application/json',
      'xml' => 'application/xml',
      'zip' => 'application/zip',
      _ => 'application/octet-stream',
    };

String? validateFile(String name, int size) {
  final ext = extOf(name);
  if (ext.isEmpty || !kAllowedExt.contains(ext)) {
    return 'Unsupported file type${ext.isEmpty ? '' : ' (.$ext)'}';
  }
  if (size <= 0) return 'File is empty';
  if (size > kMaxBytes) return 'File exceeds the 100 MB limit';
  return null;
}

String? validateEmail(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Email is required';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Enter a valid email';
  return null;
}

String? validatePassword(String? v) {
  final s = v ?? '';
  if (s.length < 8) return 'At least 8 characters';
  if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) {
    return 'Use letters and numbers';
  }
  return null;
}

class Fmt {
  static String size(int b) {
    if (b < 1024) return '$b B';
    const u = ['KB', 'MB', 'GB'];
    double v = b.toDouble();
    int i = -1;
    do {
      v /= 1024;
      i++;
    } while (v >= 1024 && i < u.length - 1);
    return '${v.toStringAsFixed(v < 10 ? 1 : 0)} ${u[i]}';
  }

  static String date(DateTime? d) {
    if (d == null) return '—';
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${m[d.month - 1]} ${d.day}, ${d.year}';
  }
}
