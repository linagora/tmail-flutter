
class HtmlInteraction {
  static const String scrollRightEndAction = 'ScrollRightEndAction';
  static const String scrollLeftEndAction = 'ScrollLeftEndAction';
  static const String scrollEventJSChannelName = 'ScrollEventListener';
  static const String contentSizeChangedEventJSChannelName = 'ContentSizeChangedEventListener';
  static const String selectionHandlesChangedJSChannelName = 'SelectionHandlesChangedListener';

  static const String _arabicDigits = r'\u0660-\u0669\u06F0-\u06F9';
  static const String _rightToLeftCharacters = r'\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFC';
  static const String _lettersAndNumbers = r'\p{L}\p{N}';

  /// Posts where the selection handles sit (see `SelectionHandleAreas`) once
  /// per frame while the selection, a scroll position or the layout changes,
  /// and an empty list once when the selection collapses.
  static const String scriptsReportSelectionHandles = '''
    <script type="text/javascript">
      (function() {
        let isReportScheduled = false;
        let hasReportedHandles = false;
        let isZoomLeftOutOfRects = null;

        function getTextRects(node, start, end) {
          const textRange = document.createRange();
          textRange.setStart(node, start);
          textRange.setEnd(node, end);
          return Array.from(textRange.getClientRects()).filter(rect => rect.width > 0 && rect.height > 0);
        }

        function getSelectedOffsets(range, node) {
          return {
            start: node === range.startContainer ? range.startOffset : 0,
            end: node === range.endContainer ? range.endOffset : node.length
          };
        }

        // Collapsed white space and zero-width characters have no rect. Bisect, since measuring each character of a long run would stall the frame.
        function findOuterOffset(node, offsets, isStart) {
          const outermost = isStart ? offsets.start : offsets.end - 1;
          if (getTextRects(node, outermost, outermost + 1).length > 0) return outermost;
          let low = offsets.start;
          let high = offsets.end - 1;
          while (low < high) {
            const middle = Math.floor((low + high) / 2);
            const isAtOrBeforeMiddle = isStart
              ? getTextRects(node, offsets.start, middle + 1).length > 0
              : getTextRects(node, middle + 1, offsets.end).length === 0;
            if (isAtOrBeforeMiddle) high = middle; else low = middle + 1;
          }
          return low;
        }

        function containsCenter(rect, inner) {
          const x = (inner.left + inner.right) / 2;
          const y = (inner.top + inner.bottom) / 2;
          return rect.left <= x && x <= rect.right && rect.top <= y && y <= rect.bottom;
        }

        // Punctuation and emoji have no direction of their own and take the one of the paragraph.
        function isRightToLeftAt(node, offset) {
          const character = node.data[offset];
          // Arabic digits are drawn left to right.
          if (/[$_arabicDigits]/.test(character)) return false;
          if (/[$_rightToLeftCharacters]/.test(character)) return true;
          if (/[$_lettersAndNumbers]/u.test(character)) return false;
          return getComputedStyle(node.parentElement).direction === 'rtl';
        }

        // The CSS direction is the one of the paragraph, not of the text in it, so the side is the one the outermost character sits on.
        function getEdgeX(rect, character, isRightWhenAlone) {
          const gapDifference = (character.left - rect.left) - (rect.right - character.right);
          const isAlone = Math.abs(gapDifference) < 0.5;
          const isOnRight = isAlone ? isRightWhenAlone : gapDifference > 0;
          return isOnRight ? rect.right : rect.left;
        }

        function findTextEdge(range, node, isStart) {
          if (!range.intersectsNode(node)) return null;
          const offsets = getSelectedOffsets(range, node);
          const rects = getTextRects(node, offsets.start, offsets.end);
          if (rects.length === 0) return null;
          const outerRect = isStart ? rects[0] : rects[rects.length - 1];
          const outerOffset = findOuterOffset(node, offsets, isStart);
          const character = getTextRects(node, outerOffset, outerOffset + 1)[0] || outerRect;
          const rect = rects.find(rect => containsCenter(rect, character)) || outerRect;
          return { node: node, x: getEdgeX(rect, character, isStart === isRightToLeftAt(node, outerOffset)), top: rect.top, bottom: rect.bottom };
        }

        function createTextWalker(range, container, offset) {
          const walker = document.createTreeWalker(range.commonAncestorContainer, NodeFilter.SHOW_TEXT);
          walker.currentNode = container.childNodes[offset] || container;
          return walker;
        }

        function findFirstTextEdge(range) {
          const walker = createTextWalker(range, range.startContainer, range.startOffset);
          let node = walker.currentNode.nodeType === Node.TEXT_NODE ? walker.currentNode : walker.nextNode();
          while (node && range.comparePoint(node, 0) !== 1) {
            const edge = findTextEdge(range, node, true);
            if (edge) return edge;
            node = walker.nextNode();
          }
          return null;
        }

        function findLastTextEdge(range) {
          const container = range.endContainer;
          const walker = createTextWalker(range, container, range.endOffset);
          let node = container.nodeType === Node.TEXT_NODE ? container : walker.currentNode !== container ? walker.previousNode() : walker.lastChild() || walker.previousNode();
          while (node && range.intersectsNode(node)) {
            const edge = findTextEdge(range, node, false);
            if (edge) return edge;
            node = walker.previousNode();
          }
          return null;
        }

        // WebKit still returns rects inside a CSS zoom unscaled, while Chrome scales them.
        function isZoomLeftOutOfRectsOnce() {
          if (isZoomLeftOutOfRects === null) {
            const probe = document.createElement('div');
            probe.style.cssText = 'zoom:0.5;position:absolute;visibility:hidden';
            const content = document.createElement('div');
            content.style.width = '100px';
            probe.appendChild(content);
            document.documentElement.appendChild(probe);
            isZoomLeftOutOfRects = content.getBoundingClientRect().width > 75;
            probe.remove();
          }
          return isZoomLeftOutOfRects;
        }

        function getZoomOf(node) {
          let zoom = 1;
          for (let element = node.parentElement; element; element = element.parentElement) {
            zoom *= parseFloat(getComputedStyle(element).zoom) || 1;
          }
          return zoom;
        }

        function getVisibleEdge(edge) {
          const zoom = isZoomLeftOutOfRectsOnce() ? getZoomOf(edge.node) : 1;
          return [edge.x * zoom, edge.top * zoom, edge.bottom * zoom];
        }

        // Range.getClientRects also returns the border box of each fully selected element, so the handles are measured on text only.
        function getHandleEdges(selection) {
          if (!selection || selection.isCollapsed || selection.rangeCount === 0) return [];
          const range = selection.getRangeAt(0);
          const first = findFirstTextEdge(range);
          const last = findLastTextEdge(range);
          if (!first || !last) return [];
          return getVisibleEdge(first).concat(getVisibleEdge(last));
        }

        function reportHandles() {
          isReportScheduled = false;
          const edges = getHandleEdges(window.getSelection());
          if (edges.length === 0 && !hasReportedHandles) return;
          hasReportedHandles = edges.length > 0;
          window.flutter_inappwebview.callHandler('$selectionHandlesChangedJSChannelName', edges);
        }

        function scheduleReport() {
          if (isReportScheduled) return;
          isReportScheduled = true;
          requestAnimationFrame(reportHandles);
        }

        function scheduleReportWhileSelected() {
          if (hasReportedHandles) scheduleReport();
        }

        document.addEventListener('selectionchange', scheduleReport);
        window.addEventListener('scroll', scheduleReportWhileSelected, { capture: true, passive: true });
        // A reflow, such as an image loading above the selection or a rotation, moves the handles without a selectionchange.
        new ResizeObserver(scheduleReportWhileSelected).observe(document.documentElement);
      })();
    </script>
  ''';

  static const String runScriptsHandleScrollEvent = '''
    let contentElement = document.getElementsByClassName('tmail-content')[0];
    var xDown = null;                                                        
    var yDown = null;
    
    contentElement.addEventListener('touchstart', handleTouchStart, false);
    contentElement.addEventListener('touchmove', handleTouchMove, false);
    
    function getTouches(evt) {
      return evt.touches || evt.originalEvent.touches;
    }                                                     
                                                                             
    function handleTouchStart(evt) {
      const firstTouch = getTouches(evt)[0];                                      
      xDown = firstTouch.clientX;                                      
      yDown = firstTouch.clientY;                                     
    }                                               
                                                                             
    function handleTouchMove(evt) {
      if (!xDown || !yDown) {
        return;
      }
  
      var xUp = evt.touches[0].clientX;                                    
      var yUp = evt.touches[0].clientY;
  
      var xDiff = xDown - xUp;
      var yDiff = yDown - yUp;
                                                                           
      if (Math.abs(xDiff) > Math.abs(yDiff)) {
        let newScrollLeft = contentElement.scrollLeft;
        let scrollWidth = contentElement.scrollWidth;
        let offsetWidth = contentElement.offsetWidth;
        let maxOffset = Math.round(scrollWidth - offsetWidth);
        let scrollLeftRounded = Math.round(newScrollLeft);
         
        if (xDiff > 0) {
          if (maxOffset === scrollLeftRounded || 
              maxOffset === (scrollLeftRounded + 1) || 
              maxOffset === (scrollLeftRounded - 1)) {
            window.flutter_inappwebview.callHandler('$scrollEventJSChannelName', '$scrollRightEndAction');
          }
        } else {
          if (scrollLeftRounded === 0) {
            window.flutter_inappwebview.callHandler('$scrollEventJSChannelName', '$scrollLeftEndAction');
          }
        }                       
      }
      
      xDown = null;
      yDown = null;                                             
    }
  ''';

  static const String scriptsHandleContentSizeChanged = '''
    <script type="text/javascript">
      const bodyResizeObserver = new ResizeObserver(entries => {
        window.flutter_inappwebview.callHandler('$contentSizeChangedEventJSChannelName', '');
      })
      
      bodyResizeObserver.observe(document.body)
    </script>
  ''';

  static const String scriptsHandleLazyLoadingBackgroundImage = '''
    <script type="text/javascript">
      const lazyImages = document.querySelectorAll('[lazy]');
      const lazyImageObserver = new IntersectionObserver((entries, observer) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            const lazyImage = entry.target;
            const src = lazyImage.dataset.src;
            lazyImage.tagName.toLowerCase() === 'img'
              ? lazyImage.src = src
              : lazyImage.style.backgroundImage = "url(\'" + src + "\')";
            lazyImage.removeAttribute('lazy');
            observer.unobserve(lazyImage);
          }
        });
      });
      
      lazyImages.forEach((lazyImage) => {
        lazyImageObserver.observe(lazyImage);
      });
    </script>
  ''';

  static const String scriptHandleInvokePrinterOnBrowser = '''
    <script type="text/javascript">
      document.body.onload = function() {
        window.print();
      };
    </script>
  ''';

  static String generateNormalizeImageScript(double displayWidth) {
    return '''
      <script type="text/javascript">
        const displayWidth = $displayWidth;
    
        const sizeUnits = ['px', 'in', 'cm', 'mm', 'pt', 'pc'];
    
        function convertToPx(value, unit) {
          switch (unit.toLowerCase()) {
            case 'px': return value;
            case 'in': return value * 96;
            case 'cm': return value * 37.8;
            case 'mm': return value * 3.78;
            case 'pt': return value * (96 / 72);
            case 'pc': return value * (96 / 6);
            default: return value;
          }
        }
    
        function removeWidthHeightFromStyle(style) {
          // Remove width and height properties from style string
          style = style.replace(/width\\s*:\\s*[\\d.]+[a-zA-Z%]+\\s*;?/gi, '');
          style = style.replace(/height\\s*:\\s*[\\d.]+[a-zA-Z%]+\\s*;?/gi, '');
          style = style.trim();
          if (style.length && !style.endsWith(';')) {
            style += ';';
          }
          return style;
        }
    
        function extractWidthHeightFromStyle(style) {
          // Extract width and height values with units from style string
          const result = {};
          const widthMatch = style.match(/width\\s*:\\s*([\\d.]+)([a-zA-Z%]+)\\s*;?/);
          const heightMatch = style.match(/height\\s*:\\s*([\\d.]+)([a-zA-Z%]+)\\s*;?/);
    
          if (widthMatch) {
            const value = parseFloat(widthMatch[1]);
            const unit = widthMatch[2];
            if (!isNaN(value) && unit) {
              result['width'] = { value, unit };
            }
          }
    
          if (heightMatch) {
            const value = parseFloat(heightMatch[1]);
            const unit = heightMatch[2];
            if (!isNaN(value) && unit) {
              result['height'] = { value, unit };
            }
          }
    
          return result;
        }
    
        function normalizeStyleAttribute(attrs) {
          // Normalize style attribute to ensure proper responsive behavior
          let style = attrs['style'];
          
          if (!style) {
            attrs['style'] = 'max-width:100%;height:auto;display:inline;';
            return;
          }
    
          style = style.trim();
          const dimensions = extractWidthHeightFromStyle(style);
          const hasWidth = dimensions.hasOwnProperty('width');
    
          if (hasWidth) {
            const widthData = dimensions['width'];
            const widthPx = convertToPx(widthData.value, widthData.unit);
    
            if (displayWidth !== undefined &&
                widthPx > displayWidth &&
                sizeUnits.includes(widthData.unit)) {
              style = removeWidthHeightFromStyle(style).trim();
            }
          }
    
          // Ensure proper style string formatting
          if (style.length && !style.endsWith(';')) {
            style += ';';
          }
    
          // Add responsive defaults if missing
          if (!style.includes('max-width')) {
            style += 'max-width:100%;';
          }
    
          if (!style.includes('height')) {
            style += 'height:auto;';
          }
    
          if (!style.includes('display')) {
            style += 'display:inline;';
          }
    
          attrs['style'] = style;
        }
    
        function normalizeWidthHeightAttribute(attrs) {
          // Normalize width/height attributes and remove if necessary
          const widthStr = attrs['width'];
          const heightStr = attrs['height'];
    
          // Remove attribute if value is null or undefined
          if (widthStr === null || widthStr === undefined) {
            delete attrs['width'];
          } else if (displayWidth !== undefined) {
            const widthValue = parseFloat(widthStr);
            if (!isNaN(widthValue)) {
              if (widthValue > displayWidth) {
                delete attrs['width'];
                delete attrs['height'];
              }
            }
          }
    
          // Remove height attribute if value is null or undefined
          if (heightStr === null || heightStr === undefined) {
            delete attrs['height'];
          }
        }
    
        function normalizeImageSize(attrs) {
          // Apply both style and attribute normalization
          normalizeWidthHeightAttribute(attrs);
          normalizeStyleAttribute(attrs);
        }
    
        function applyImageNormalization() {
          // Process all images on the page
          document.querySelectorAll('img').forEach(img => {
            const attrs = {
              style: img.getAttribute('style'),
              width: img.getAttribute('width'),
              height: img.getAttribute('height')
            };
    
            normalizeImageSize(attrs);
    
            // Handle style attribute
            if (attrs.style !== null && attrs.style !== undefined) {
              img.setAttribute('style', attrs.style);
            } else {
              img.removeAttribute('style');
            }
    
            // Handle width attribute
            if ('width' in attrs && attrs.width !== null && attrs.width !== undefined) {
              img.setAttribute('width', attrs.width);
            } else {
              img.removeAttribute('width');
            }
    
            // Handle height attribute
            if ('height' in attrs && attrs.height !== null && attrs.height !== undefined) {
              img.setAttribute('height', attrs.height);
            } else {
              img.removeAttribute('height');
            }
          });
        }
        
        function safeApplyImageNormalization() {
          // Error-safe wrapper for the normalization function
          try {
            applyImageNormalization();
          } catch (e) {
            console.error('Image normalization failed:', e);
          }
        }
        
        // Run normalization when page loads
        window.onload = safeApplyImageNormalization;
      </script>
    ''';
  }

  static const scriptsDisableZoom = '''
    <script type="text/javascript">
      document.addEventListener('wheel', function(e) {
        e.ctrlKey && e.preventDefault();
      }, {
        passive: false,
      });
      window.addEventListener('keydown', disableZoomControl);
      
      window.addEventListener('pagehide', (event) => {
        window.removeEventListener('keydown', disableZoomControl);
      });
      
      function disableZoomControl(event) {
        if (event.metaKey || event.ctrlKey) {
          switch (event.key) {
            case '=':
            case '-':
              event.preventDefault();
              break;
          }
        }
      }
    </script>
  ''';

  static String scriptsWheelEventListener({
    required String viewId,
    required String onScrollChangedEvent,
  }) => '''
    <script type="text/javascript">
      function onWheel(e) { 
        const deltaY = event.deltaY;
        window.parent.postMessage(JSON.stringify({
          "view": "$viewId",
          "type": "toDart: $onScrollChangedEvent",
          "deltaY": deltaY
        }), "*");
      }
      
      window.addEventListener('wheel', onWheel, { passive: true });
      
      window.addEventListener('pagehide', (event) => {
        window.removeEventListener('wheel', onWheel);
      });
    </script>
  ''';

  static String scriptsTouchEventListener({
    required String viewId,
    required String onScrollChangedEvent,
    required String onScrollEndEvent,
  }) => '''
    <script type="text/javascript">
      let lastY = 0;
      let lastTime = 0;
      let velocity = 0;
    
      function onTouchStart(e) { 
        lastY = e.touches[0].clientY;
        lastTime = performance.now();
        velocity = 0;
      }
    
      function onTouchMove(e) { 
        const now = performance.now();
        const y = e.touches[0].clientY;
        const dy = lastY - y;
        const dt = now - lastTime;
    
        if (dt > 0) {
          velocity = dy / dt; // px per ms
          velocity = Math.max(Math.min(velocity, 2), -2); // clamp velocity
        }
    
        lastY = y;
        lastTime = now;
    
        window.parent.postMessage(JSON.stringify({
          view: "$viewId",
          type: "toDart: $onScrollChangedEvent",
          deltaY: dy,
        }), '*');
      }
    
      function onTouchEnd(e) { 
        window.parent.postMessage(JSON.stringify({
          view: "$viewId",
          type: "toDart: $onScrollEndEvent",
          velocity: velocity,
        }), '*');
      }
    
      window.addEventListener('touchstart', onTouchStart, { passive: true });
      window.addEventListener('touchmove', onTouchMove, { passive: true });
      window.addEventListener('touchend', onTouchEnd, { passive: true });
    
      window.addEventListener('pagehide', () => {
        window.removeEventListener('touchstart', onTouchStart);
        window.removeEventListener('touchmove', onTouchMove);
        window.removeEventListener('touchend', onTouchEnd);
      });
    </script>

  ''';

  static String scriptHandleIframeKeyboardListener(String viewId) => '''
    <script type="text/javascript">
      window.addEventListener('keydown', handleIframeKeydown);
      
      window.addEventListener('pagehide', (event) => {
        window.removeEventListener('keydown', handleIframeKeydown);
      });
      
      function handleIframeKeydown(event) {
        const payload = {
          view: '$viewId',
          type: 'toDart: iframeKeydown',
          key: event.key,
          code: event.code,
          shift: event.shiftKey
        };
        window.parent.postMessage(JSON.stringify(payload), "*");
      }
    </script>
  ''';

  static String scriptsHandleIframeClickListener(String viewId) => '''
    <script type="text/javascript">
      document.addEventListener('click', function (e) {
        try {
          const payload = {
            view: '$viewId',
            type: 'toDart: iframeClick',
          };
          window.parent.postMessage(JSON.stringify(payload), "*");
        } catch (_) {}
      });
    </script>
  ''';

  static String scriptsHandleIframeLinkHoverListener(String viewId) => '''
    <script type="text/javascript">
      document.addEventListener("mouseover", function (e) {
        const target = e.target;
        if (target.tagName.toLowerCase() === "a") {
          const rect = target.getBoundingClientRect();
          
          const payload = {
            view: '$viewId',
            type: 'toDart: iframeLinkHover',
            url: target.href,
            rect: {
              x: rect.x,
              y: rect.y,
              width: rect.width,
              height: rect.height
            }
          };
          window.parent.postMessage(JSON.stringify(payload), "*");
        }
      });
    
      document.addEventListener("mouseout", function (e) {
        const target = e.target;
        if (target.tagName.toLowerCase() === "a") {
          const payload = {
            view: '$viewId',
            type: 'toDart: iframeLinkOut'
          };
          window.parent.postMessage(JSON.stringify(payload), "*");
        }
      });
    </script>
  ''';
}