import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_svg/svg.dart';

class CommonTargetIcon extends StatelessWidget {
  final String src;
  final double size;

  const CommonTargetIcon({super.key, required this.src, required this.size});

  Widget _defaultIcon() {
    return Icon(IconsExt.target, size: size);
  }

  Widget _buildIcon() {
    if (src.isEmpty) {
      return _defaultIcon();
    }

    final base64 = src.getBase64;
    if (base64 != null) {
      return Image.memory(
        base64,
        gaplessPlayback: true,
        errorBuilder: (_, error, _) {
          return _defaultIcon();
        },
      );
    }

    return ImageCacheWidget(src: src, defaultWidget: _defaultIcon());
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: size, height: size, child: _buildIcon());
  }
}

final _cacheMange = LocalImageCacheManager();

class ImageCacheWidget extends StatefulWidget {
  final String src;
  final Widget defaultWidget;
  final BaseCacheManager? cache;

  const ImageCacheWidget({
    super.key,
    required this.src,
    required this.defaultWidget,
    this.cache,
  });

  @override
  State<ImageCacheWidget> createState() => _ImageCacheWidgetState();
}

class _ImageCacheWidgetState extends State<ImageCacheWidget> {
  final ValueNotifier<File?> _imageNotifier = ValueNotifier(null);
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _getImageFormCache();
  }

  @override
  void didUpdateWidget(covariant ImageCacheWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src == widget.src && oldWidget.cache == widget.cache) {
      return;
    }
    _imageNotifier.value = null;
    _getImageFormCache();
  }

  void _getImageFormCache() async {
    final generation = ++_generation;
    final src = widget.src;
    final cache = widget.cache ?? _cacheMange;
    try {
      final cacheFile = await cache.getFileFromCache(src);
      if (!mounted || generation != _generation) {
        return;
      }
      if (cacheFile != null) {
        _imageNotifier.value = cacheFile.file;
        if (cacheFile.validTill.isAfter(DateTime.now())) {
          return;
        }
      }
      final downloadedFile = await cache.downloadFile(src, key: src);
      // 等待期间可能已换目标或销毁，旧请求不得再写入。
      if (!mounted || generation != _generation) {
        return;
      }
      _imageNotifier.value = downloadedFile.file;
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }
      _imageNotifier.value = null;
    }
  }

  @override
  void dispose() {
    _imageNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<File?>(
      valueListenable: _imageNotifier,
      builder: (_, data, _) {
        if (data == null) {
          return widget.defaultWidget;
        }
        return widget.src.isSvg
            ? SvgPicture.file(
                data,
                errorBuilder: (_, _, _) => widget.defaultWidget,
              )
            : Image.file(data, errorBuilder: (_, _, _) => widget.defaultWidget);
      },
    );
  }
}
