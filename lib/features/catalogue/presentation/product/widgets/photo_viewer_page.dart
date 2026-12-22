import 'package:material_ui/material_ui.dart';

import '../../../../../shared/widgets/app_network_image.dart';

/// Photos en plein écran : glisser pour changer, pincer pour zoomer.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({super.key, required this.photos, this.initialIndex = 0, this.onIndexChanged});

  final List<String?> photos;
  final int initialIndex;
  final ValueChanged<int>? onIndexChanged;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos.isEmpty ? <String?>[null] : widget.photos;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
            itemCount: photos.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              widget.onIndexChanged?.call(i);
            },
            itemBuilder: (_, i) {
              return InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                onInteractionEnd: (_) {},
                onInteractionUpdate: (d) {
                  final zoomed = d.scale > 1.01;
                  if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                },
                child: Center(child: AppNetworkImage(photos[i], fit: BoxFit.contain)),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Fermer',
                    color: Colors.white,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                  const Spacer(),
                  if (photos.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        '${_index + 1} / ${photos.length}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
