import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import '../database/database.dart';
import '../services/book_format_handler.dart';
import '../services/book_service.dart';

// ReaderScreen is a StatefulWidget because it owns a PdfViewerController,
// which needs to be created, listened to, and disposed over the widget's lifetime.
class ReaderScreen extends StatefulWidget {
  final Book book;
  const ReaderScreen({super.key, required this.book});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PdfViewerController _controller;
  int _currentPage = 1;
  bool _didJumpToLastPage = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.book.lastPage > 0 ? widget.book.lastPage : 1;
    _controller = PdfViewerController();
    // addListener registers a callback that fires whenever the controller changes
    // (page turn, zoom, document ready, etc.)
    _controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (!_controller.isReady) return;

    // Jump to the saved page once, on first ready signal
    if (!_didJumpToLastPage) {
      _didJumpToLastPage = true;
      if (widget.book.lastPage > 1) {
        _controller.goToPage(pageNumber: widget.book.lastPage);
      }
    }

    // Keep _currentPage in sync so the page indicator stays up to date
    final page = _controller.pageNumber;
    if (page != null && page != _currentPage) {
      setState(() => _currentPage = page);
    }
  }

  @override
  void dispose() {
    // dispose() is called when the user navigates back.
    // We save progress here without await — "fire and forget" is fine
    // because losing a page save is not critical.
    BookService().updateReadingProgress(widget.book.id, _currentPage);
    _controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final handler = formatHandlers[widget.book.format];

    if (handler == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.book.title)),
        body: Center(
          child: Text('No reader available for format: ${widget.book.format}'),
        ),
      );
    }

    final totalPages = widget.book.totalPages;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        title: Text(widget.book.title, style: const TextStyle(fontSize: 14)),
        actions: [
          // Page indicator in the top-right corner
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                totalPages != null
                    ? 'p.$_currentPage / $totalPages'
                    : 'p.$_currentPage',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      // PdfViewerController is passed here so we can read/control the viewer state
      body: PdfViewer.file(
        widget.book.filePath,
        controller: _controller,
      ),
    );
  }
}
