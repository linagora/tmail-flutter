typedef ListUnsubscribeUrls = ({
  List<String> mailto,
  bool hasMailtoOutsideComments,
  List<String> bracketed,
  List<String> bare,
  CommentUrls inComments,
});

typedef CommentUrls = ({List<String> bracketed, List<String> bare});

/// Reads the URLs of a List-Unsubscribe header (RFC 2369) from left to right,
/// in linear time: the body of each pair of angle brackets, each bare http(s)
/// URL that starts a word of the text around them, and each mailto link, in
/// angle brackets or not. The URLs inside comments are kept apart, except when
/// comments hold the only mailto links.
class ListUnsubscribeScanner {
  ListUnsubscribeScanner(this._header)
    : _commentEnds = _findCommentEnds(_header);

  /// The body may hold commas. It excludes `<` as well as `>`, so an unclosed
  /// `<` stops at the next `<` instead of scanning to the end of the header
  /// from every `<`, which keeps the scan linear.
  static final RegExp _bracketedUrl = RegExp(r'<([^<>]*)>');

  /// Whitespace, with the characters that `\s` leaves out: U+0085, which
  /// [String.trim] removes, and the zero-width ones.
  static const String _blank = r'\s\u0085\u200B-\u200D';

  static final RegExp _notBlank = RegExp('[^$_blank]');

  static final RegExp _bareUrl = RegExp('https?://[^,<>$_blank]+', caseSensitive: false);

  static final RegExp _bareText = RegExp('[^,<>($_blank]+');

  /// Reads the inside of a comment: an entry in angle brackets, a bare http(s)
  /// URL that starts a word, or any other word, so that no URL starts in it.
  static final RegExp _commentToken = RegExp(
    '${_bracketedUrl.pattern}|(${_bareUrl.pattern})|[^,<>()$_blank]+',
    caseSensitive: false,
  );

  static const String _mailtoPrefix = 'mailto:';

  static final RegExp _mailtoLink = RegExp('$_mailtoPrefix[^>,]*');

  /// A mailto link may be percent-encoded as a whole, its `?` included.
  static final RegExp _queryStart = RegExp(r'\?|%3F', caseSensitive: false);

  static final RegExp _webLinkStart = RegExp('https?://', caseSensitive: false);

  final String _header;
  final Map<int, int> _commentEnds;
  final List<({int start, int end})> _skippedComments = [];
  final List<String> _bracketedUrls = [];
  final List<String> _bareUrls = [];
  int _position = 0;

  ListUnsubscribeUrls readUrls() {
    while (_position < _header.length) {
      switch (_header[_position]) {
        case '(':
          _skipComment();
        case '<':
          _readBracketedUrl();
        default:
          _readBareText();
      }
    }
    // The mailto links inside comments count only when there is no other, so
    // that the mail can still be unsubscribed from.
    final mailtoLinks = _readMailtoLinksOutsideComments();
    return (
      mailto: mailtoLinks.isNotEmpty ? mailtoLinks : _readAllMailtoLinks(),
      hasMailtoOutsideComments: mailtoLinks.isNotEmpty,
      bracketed: _bracketedUrls,
      bare: _bareUrls,
      inComments: _readUrlsInsideComments(),
    );
  }

  List<String> _readAllMailtoLinks() =>
    _mailtoLink.allMatches(_header).map((match) => match.group(0)!).toList();

  CommentUrls _readUrlsInsideComments() {
    final CommentUrls urls = (bracketed: [], bare: []);
    for (final comment in _skippedComments) {
      final text = _header.substring(comment.start + 1, comment.end - 1);
      for (final token in _commentToken.allMatches(text)) {
        final bracketedUrl = token.group(1);
        final bareUrl = token.group(2);
        if (bracketedUrl != null) urls.bracketed.add(_trimBlanks(bracketedUrl));
        if (bareUrl != null) urls.bare.add(_cutAtUnpairedParenthesis(bareUrl));
      }
    }
    return urls;
  }

  /// An unpaired parenthesis next to a bare URL opens or closes a comment.
  static String _cutAtUnpairedParenthesis(String url) {
    final openings = <int>[];
    for (var index = 0; index < url.length; index++) {
      if (url[index] == '(') openings.add(index);
      if (url[index] != ')') continue;
      if (openings.isEmpty) return url.substring(0, index);
      openings.removeLast();
    }
    return openings.isEmpty ? url : url.substring(0, openings.first);
  }

  /// A mailto link stops at the first `>` or `,`, or at a comment that is not
  /// part of its query. One that starts in a skipped comment does not hide the
  /// one after it.
  List<String> _readMailtoLinksOutsideComments() {
    final links = <String>[];
    final comments = _skippedComments.iterator;
    var hasComment = comments.moveNext();
    var position = _header.indexOf(_mailtoPrefix);
    while (position >= 0) {
      while (hasComment && comments.current.end <= position) {
        hasComment = comments.moveNext();
      }
      final int end;
      if (hasComment && comments.current.start < position) {
        end = comments.current.end;
      } else {
        final link = _mailtoLink.matchAsPrefix(_header, position)!;
        end = link.end;
        links.add(hasComment && comments.current.start < end
          ? _cutAtComment(link.group(0)!, position, comments.current)
          : link.group(0)!);
      }
      position = _header.indexOf(_mailtoPrefix, end);
    }
    return links;
  }

  /// Ends `mailto:u@host (Unsubscribe)` at the blank before the comment. In a
  /// query, the parentheses may be part of a value, as in
  /// `?subject=Unsubscribe (list 5)`, unless they hold a web link.
  String _cutAtComment(String link, int linkStart, ({int start, int end}) comment) {
    final beforeComment = link.substring(0, comment.start - linkStart);
    if (_notBlank.matchAsPrefix(_header, comment.start - 1) != null) return link;
    final mayBeQueryValue = beforeComment.contains(_queryStart)
      && !_header.substring(comment.start, comment.end).contains(_webLinkStart);
    return mayBeQueryValue ? link : _trimBlanks(beforeComment);
  }

  /// Maps the index of each `(` that has its `)` to the index after that `)`.
  /// Comments may nest, and escape a character with `\`. A parenthesis inside
  /// angle brackets is part of the URL, unless a comment is already open.
  static Map<int, int> _findCommentEnds(String header) {
    final openings = <int>[];
    final ends = <int, int>{};
    for (var index = 0; index < header.length; index++) {
      switch (header[index]) {
        case '<' when openings.isEmpty:
          index = (_bracketedUrl.matchAsPrefix(header, index)?.end ?? index + 1) - 1;
        case '(':
          openings.add(index);
        case ')' when openings.isNotEmpty:
          ends[openings.removeLast()] = index + 1;
        case r'\' when openings.isNotEmpty:
          index++;
      }
    }
    return ends;
  }

  /// A `(` that is never closed is plain text, so the links after it are kept.
  void _skipComment() {
    final end = _commentEnds[_position];
    if (end != null) _skippedComments.add((start: _position, end: end));
    _position = end ?? _position + 1;
  }

  void _readBracketedUrl() {
    final match = _bracketedUrl.matchAsPrefix(_header, _position);
    if (match != null) {
      _bracketedUrls.add(_trimBlanks(match.group(1)!));
    }
    _position = match?.end ?? _position + 1;
  }

  /// Keeps the zero-width characters inside the URL: they are part of its
  /// target, such as the U+200C that Persian words hold.
  static String _trimBlanks(String text) {
    final start = text.indexOf(_notBlank);
    return start < 0 ? '' : text.substring(start, text.lastIndexOf(_notBlank) + 1);
  }

  void _readBareText() {
    final url = _bareUrl.matchAsPrefix(_header, _position);
    if (url == null) {
      _position = _bareText.matchAsPrefix(_header, _position)?.end ?? _position + 1;
      return;
    }
    final urlEnd = _findBareUrlEnd(url.end);
    _bareUrls.add(_header.substring(_position, urlEnd));
    _position = urlEnd;
  }

  /// A `(` in a bare URL belongs to it, as in `https://host/Foo_(bar)`, unless
  /// its `)` comes after [wordEnd]: then a comment starts there.
  int _findBareUrlEnd(int wordEnd) {
    for (var index = _position; index < wordEnd; index++) {
      if ((_commentEnds[index] ?? 0) > wordEnd) return index;
    }
    return wordEnd;
  }
}
