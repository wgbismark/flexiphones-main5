import 'dart:async';

import 'package:flexiphones/helpers/snackbar_helper.dart';
import 'package:flexiphones/models/stock_photo_m.dart';
import 'package:flexiphones/provider/provider_class.dart';
import 'package:flexiphones/shared_widgets/generalwidgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// Holds the device's chosen photos for the add/edit-device form. The form
/// reads [tokens] when it saves (`photo_tokens[]`, first = main). Drop a
/// [ProductPhotoPicker] into the form and hand it this controller.
class ProductPhotoController extends ChangeNotifier {
  final List<ChosenPhoto> _photos = [];

  List<ChosenPhoto> get photos => List.unmodifiable(_photos);
  List<String> get tokens => _photos.map((p) => p.token).toList();
  int get count => _photos.length;
  bool get isEmpty => _photos.isEmpty;

  bool has(String sourceKey) =>
      _photos.any((p) => p.sourceKey == sourceKey);

  void add(ChosenPhoto photo) {
    _photos.add(photo);
    notifyListeners();
  }

  void removeAt(int index) {
    if (index < 0 || index >= _photos.length) return;
    _photos.removeAt(index);
    notifyListeners();
  }

  void reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final p = _photos.removeAt(oldIndex);
    _photos.insert(newIndex, p);
    notifyListeners();
  }

  /// Everything cleared — e.g. the agent changed the model.
  void clear() {
    if (_photos.isEmpty) return;
    _photos.clear();
    notifyListeners();
  }

  void touch() => notifyListeners();
}

/// The whole "add pictures" experience for one device: ready-made library
/// pictures, a paid online search, and the agent's own camera/gallery with
/// the background removed. Fully responsive — it sizes to its content and
/// never overflows, so it sits inside the scrolling device form.
class ProductPhotoPicker extends StatefulWidget {
  const ProductPhotoPicker({
    super.key,
    required this.controller,
    required this.brand,
    required this.model,
  });

  final ProductPhotoController controller;
  final String brand;
  final String model;

  @override
  State<ProductPhotoPicker> createState() => _ProductPhotoPickerState();
}

class _ProductPhotoPickerState extends State<ProductPhotoPicker> {
  static const _gold = Color(0xFFCC9A44);

  final _picker = ImagePicker();

  List<SuggestedPhoto> _suggested = const [];
  PhotoFeatures _features = const PhotoFeatures();
  bool _loadingSuggested = false;
  bool _removeBackground = true;

  /// How many of the agent's own photos are being prepared right now
  /// (shown as spinner tiles so progress is visible).
  int _preparing = 0;

  bool get _ready => widget.brand.trim().isNotEmpty && widget.model.trim().isNotEmpty;
  bool get _canAddMore => widget.controller.count + _preparing < _features.maxPhotos;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    if (_ready) _loadSuggested();
  }

  @override
  void didUpdateWidget(covariant ProductPhotoPicker old) {
    super.didUpdateWidget(old);
    // Brand or model changed: clear old choices and reload (doc §1).
    if (old.brand.trim() != widget.brand.trim() ||
        old.model.trim() != widget.model.trim()) {
      widget.controller.clear();
      _suggested = const [];
      if (_ready) {
        _loadSuggested();
      } else {
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    super.dispose();
  }

  void _onController() {
    if (mounted) setState(() {});
  }

  SharedProvider get _p => context.read<SharedProvider>();

  Future<void> _loadSuggested() async {
    setState(() => _loadingSuggested = true);
    final r = await _p.getStockPhotos(widget.brand, widget.model);
    if (!mounted) return;
    setState(() {
      _loadingSuggested = false;
      if (r.ok) {
        _suggested = r.suggested;
        _features = r.features;
        if (!_features.backgroundRemovalAvailable) _removeBackground = false;
      }
    });
  }

  void _toast(String message, {bool bad = false}) {
    if (!mounted) return;
    if (bad) {
      SnackbarHelper.danger(context: context, title: "Photos", message: message);
    } else {
      SnackbarHelper.info(
        context: context,
        title: "Photos",
        message: message,
        ch: Theme.of(context).colorScheme,
      );
    }
  }

  bool _guardRoom() {
    if (_ready) {
      if (_canAddMore) return true;
      _toast("You can add up to ${_features.maxPhotos} photos.");
      return false;
    }
    _toast("Choose the brand and model first.");
    return false;
  }

  // ---------------------------------------------------------------- own photo
  Future<void> _addOwnPhoto() async {
    if (!_guardRoom()) return;
    final source = await _pickSource();
    if (source == null || !mounted) return;
    XFile? file;
    try {
      // Resize on the device: longest side 1600px, ~85% JPEG, so it's well
      // under the 2MB limit before it ever leaves the phone.
      file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      _toast("Couldn't open the ${source == ImageSource.camera ? "camera" : "gallery"}.", bad: true);
      return;
    }
    if (file == null || !mounted) return;

    setState(() => _preparing++);
    final remove = _features.backgroundRemovalAvailable && _removeBackground;
    final r = await _p.prepareStockPhoto(
      filePath: file.path,
      removeBackground: _features.backgroundRemovalAvailable ? remove : null,
    );
    if (!mounted) return;
    setState(() => _preparing--);

    if (r.ok && r.token != null) {
      widget.controller.add(ChosenPhoto(
        kind: PhotoSourceKind.own,
        token: r.token!,
        previewUrl: r.previewUrl ?? "",
        backgroundRemoved: r.backgroundRemoved,
        brand: widget.brand,
        model: widget.model,
        filePath: file.path,
      ));
      HapticFeedback.lightImpact();
      if (remove && !r.backgroundRemoved) {
        _toast("We kept your original — the background couldn't be removed this time.");
      }
    } else {
      _toast(r.message ?? "Couldn't add that photo.", bad: true);
    }
  }

  Future<ImageSource?> _pickSource() {
    final ch = Theme.of(context).colorScheme;
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      backgroundColor: ch.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                "Put the phone on a plain surface and fill the picture with it.",
                textAlign: TextAlign.center,
                style: ptstyle(size: 12, weight: 400, color: ch.onSurfaceVariant, height: 1.4),
              ),
            ),
            _SheetTile(
              icon: Icons.photo_camera_rounded,
              label: "Take a photo",
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            _SheetTile(
              icon: Icons.photo_library_rounded,
              label: "Choose from gallery",
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------- library picture
  Future<void> _addLibrary(SuggestedPhoto s) async {
    final key = "lib:${s.id}";
    if (widget.controller.has(key)) {
      _toast("That picture is already added.");
      return;
    }
    if (!_guardRoom()) return;
    setState(() => _preparing++);
    final r = await _p.prepareStockPhoto(
      libraryId: s.id,
      brand: widget.brand,
      model: widget.model,
      removeBackground: false,
    );
    if (!mounted) return;
    setState(() => _preparing--);
    if (r.ok && r.token != null) {
      widget.controller.add(ChosenPhoto(
        kind: PhotoSourceKind.library,
        token: r.token!,
        previewUrl: r.previewUrl?.isNotEmpty == true ? r.previewUrl! : s.url,
        backgroundRemoved: r.backgroundRemoved,
        brand: widget.brand,
        model: widget.model,
        libraryId: s.id,
      ));
      HapticFeedback.lightImpact();
    } else {
      _toast(r.message ?? "Couldn't add that picture.", bad: true);
    }
  }

  // ------------------------------------------------------------- online search
  Future<void> _findOnline() async {
    if (!_guardRoom()) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _OnlineSearchSheet(
        brand: widget.brand,
        model: widget.model,
        accent: _gold,
        roomLeft: () => _features.maxPhotos - widget.controller.count - _preparing,
        onSearch: () => _p.searchStockPhotos(widget.brand, widget.model),
        alreadyAdded: (id) => widget.controller.has("web:$id"),
        onPrepare: (result) async {
          final r = await _p.prepareStockPhoto(
            webId: result.id,
            brand: widget.brand,
            model: widget.model,
            removeBackground: false,
          );
          if (r.ok && r.token != null) {
            widget.controller.add(ChosenPhoto(
              kind: PhotoSourceKind.web,
              token: r.token!,
              previewUrl: r.previewUrl?.isNotEmpty == true ? r.previewUrl! : result.thumbUrl,
              backgroundRemoved: r.backgroundRemoved,
              brand: widget.brand,
              model: widget.model,
              webId: result.id,
            ));
          }
          return (ok: r.ok, message: r.message);
        },
      ),
    );
    if (mounted) setState(() {});
  }

  // --------------------------------------------------------------- use original
  Future<void> _useOriginal(int index) async {
    final photos = widget.controller.photos;
    if (index < 0 || index >= photos.length) return;
    final photo = photos[index];
    if (photo.busy) return;
    setState(() => photo.busy = true);
    widget.controller.touch();
    final r = await _p.prepareStockPhoto(
      filePath: photo.filePath,
      libraryId: photo.libraryId,
      webId: photo.webId,
      brand: photo.filePath == null ? photo.brand : null,
      model: photo.filePath == null ? photo.model : null,
      removeBackground: false,
    );
    if (!mounted) return;
    photo.busy = false;
    if (r.ok && r.token != null) {
      photo.token = r.token!;
      if (r.previewUrl?.isNotEmpty == true) photo.previewUrl = r.previewUrl!;
      photo.backgroundRemoved = r.backgroundRemoved;
    } else {
      _toast(r.message ?? "Couldn't switch to the original.", bad: true);
    }
    widget.controller.touch();
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final count = widget.controller.count;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title + counter
        Row(
          children: [
            Expanded(
              child: Text(
                "Photos",
                style: ptstyle(size: 16, weight: 800, color: ch.onSurface)
                    .copyWith(letterSpacing: -0.3),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                "$count/${_features.maxPhotos}",
                key: ValueKey(count),
                style: ptstyle(
                  size: 12,
                  weight: 600,
                  color: count == 0 ? ch.onSurfaceVariant : _gold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          "Add up to ${_features.maxPhotos}. The first is the main one — drag to reorder. Check the colour matches.",
          style: ptstyle(size: 11.5, weight: 400, color: ch.onSurfaceVariant, height: 1.4),
        ),
        const SizedBox(height: 14),

        // Chosen photos strip (or empty hint)
        _ChosenStrip(
          photos: widget.controller.photos,
          preparing: _preparing,
          gold: _gold,
          onRemove: widget.controller.removeAt,
          onReorder: widget.controller.reorder,
          onUseOriginal: _useOriginal,
        ),

        // Ready-made library pictures
        if (_loadingSuggested) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                "Looking for ready-made pictures…",
                style: ptstyle(size: 12, weight: 400, color: ch.onSurfaceVariant),
              ),
            ],
          ),
        ] else if (_suggested.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            "Ready-made pictures",
            style: ptstyle(size: 13, weight: 700, color: ch.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            "Used by other agents for this model — free and instant.",
            style: ptstyle(size: 11, weight: 400, color: ch.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _suggested.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final s = _suggested[i];
                final added = widget.controller.has("lib:${s.id}");
                return _SuggestedTile(
                  url: s.url,
                  added: added,
                  gold: _gold,
                  onTap: added ? null : () => _addLibrary(s),
                );
              },
            ),
          ),
        ],

        // Remove-background switch (only if the server offers it)
        if (_features.backgroundRemovalAvailable) ...[
          const SizedBox(height: 16),
          _RemoveBgSwitch(
            value: _removeBackground,
            accent: ch.primary,
            onChanged: (v) => setState(() => _removeBackground = v),
          ),
        ],

        const SizedBox(height: 14),
        // Two actions — always side by side, never overflowing.
        Row(
          children: [
            if (_features.searchAvailable)
              Expanded(
                child: _ActionButton(
                  icon: Icons.travel_explore_rounded,
                  label: "Find online",
                  filled: false,
                  onTap: _canAddMore ? _findOnline : null,
                ),
              ),
            if (_features.searchAvailable) const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                icon: Icons.add_a_photo_rounded,
                label: "Take / upload",
                filled: true,
                onTap: _canAddMore ? _addOwnPhoto : null,
              ),
            ),
          ],
        ),
        if (!_canAddMore && count > 0) ...[
          const SizedBox(height: 8),
          Text(
            "That's the most photos for one device.",
            style: ptstyle(size: 11, weight: 400, color: ch.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

// =====================================================================
// Chosen photos strip — reorderable, with Main badge, remove and the
// "Use original" chip where the background was removed.
// =====================================================================
class _ChosenStrip extends StatelessWidget {
  const _ChosenStrip({
    required this.photos,
    required this.preparing,
    required this.gold,
    required this.onRemove,
    required this.onReorder,
    required this.onUseOriginal,
  });

  final List<ChosenPhoto> photos;
  final int preparing;
  final Color gold;
  final ValueChanged<int> onRemove;
  final void Function(int, int) onReorder;
  final ValueChanged<int> onUseOriginal;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty && preparing == 0) {
      return _EmptyHint();
    }

    const tileW = 112.0;
    return SizedBox(
      height: 150,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        onReorder: onReorder,
        proxyDecorator: (child, index, animation) => Material(
          color: Colors.transparent,
          child: child,
        ),
        footer: preparing > 0
            ? Padding(
                key: const ValueKey("__preparing__"),
                padding: const EdgeInsets.only(left: 2),
                child: Row(
                  children: List.generate(
                    preparing,
                    (i) => Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: _PreparingTile(),
                    ),
                  ),
                ),
              )
            : null,
        itemCount: photos.length,
        itemBuilder: (context, index) {
          final photo = photos[index];
          return Padding(
            key: ValueKey("photo_${photo.sourceKey}_$index"),
            padding: const EdgeInsets.only(right: 10),
            child: SizedBox(
              width: tileW,
              child: ReorderableDelayedDragStartListener(
                index: index,
                child: _ChosenTile(
                  photo: photo,
                  isMain: index == 0,
                  gold: gold,
                  onRemove: () => onRemove(index),
                  onUseOriginal: () => onUseOriginal(index),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChosenTile extends StatelessWidget {
  const _ChosenTile({
    required this.photo,
    required this.isMain,
    required this.gold,
    required this.onRemove,
    required this.onUseOriginal,
  });

  final ChosenPhoto photo;
  final bool isMain;
  final Color gold;
  final VoidCallback onRemove;
  final VoidCallback onUseOriginal;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _PhotoImage(url: photo.previewUrl, size: 112),
            ),
            if (photo.busy)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ColoredBox(
                    color: Colors.black.withOpacity(0.35),
                    child: const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Main badge
            if (isMain)
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: gold,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    "Main",
                    style: ptstyle(size: 10, weight: 700, color: Colors.white),
                  ),
                ),
              ),
            // Remove
            Positioned(
              right: 4,
              top: 4,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.55),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
        SizedBox(
          height: 30,
          child: photo.backgroundRemoved
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: photo.busy ? null : onUseOriginal,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      "Use original",
                      style: ptstyle(size: 11, weight: 600, color: ch.primary),
                    ),
                  ),
                )
              : Center(
                  child: Text(
                    isMain ? "Main photo" : "Drag to reorder",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ptstyle(size: 10, weight: 400, color: ch.onSurfaceVariant),
                  ),
                ),
        ),
      ],
    );
  }
}

class _PreparingTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            color: ch.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
        SizedBox(
          height: 30,
          child: Center(
            child: Text(
              "Preparing…",
              style: ptstyle(size: 10, weight: 400, color: ch.onSurfaceVariant),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
      decoration: BoxDecoration(
        color: ch.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ch.onSurfaceVariant.withOpacity(0.12)),
      ),
      child: Column(
        children: [
          Icon(Icons.photo_library_outlined, size: 30, color: ch.onSurfaceVariant.withOpacity(0.5)),
          const SizedBox(height: 8),
          Text(
            "No photos yet",
            style: ptstyle(size: 13, weight: 600, color: ch.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            "Use a ready-made picture, find one online, or take your own.",
            textAlign: TextAlign.center,
            style: ptstyle(size: 11.5, weight: 400, color: ch.onSurfaceVariant, height: 1.4),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// Ready-made library tile
// =====================================================================
class _SuggestedTile extends StatelessWidget {
  const _SuggestedTile({
    required this.url,
    required this.added,
    required this.gold,
    required this.onTap,
  });

  final String url;
  final bool added;
  final Color gold;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 92,
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _PhotoImage(url: url, size: 92),
            ),
            if (added)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ColoredBox(
                    color: Colors.black.withOpacity(0.45),
                    child: const Center(
                      child: Icon(Icons.check_circle_rounded, color: Colors.white, size: 26),
                    ),
                  ),
                ),
              )
            else
              Positioned(
                right: 5,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: gold, shape: BoxShape.circle),
                  child: const Icon(Icons.add_rounded, size: 15, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// A network image that NEVER shows a broken/red box — soft placeholder
// while loading and on error, so there are no debug stripes anywhere.
// =====================================================================
class _PhotoImage extends StatelessWidget {
  const _PhotoImage({required this.url, required this.size});
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    Widget placeholder(IconData icon) => Container(
          width: size,
          height: size,
          color: ch.surfaceContainerHighest,
          child: Icon(icon, color: ch.onSurfaceVariant.withOpacity(0.4), size: size * 0.3),
        );
    if (url.isEmpty) return placeholder(Icons.image_outlined);
    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          width: size,
          height: size,
          color: ch.surfaceContainerHighest,
          child: const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
      errorBuilder: (_, __, ___) => placeholder(Icons.broken_image_outlined),
    );
  }
}

// =====================================================================
// Small pieces
// =====================================================================
class _RemoveBgSwitch extends StatelessWidget {
  const _RemoveBgSwitch({
    required this.value,
    required this.accent,
    required this.onChanged,
  });
  final bool value;
  final Color accent;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: ch.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_fix_high_rounded, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Remove the background",
                  style: ptstyle(size: 13, weight: 600, color: ch.onSurface),
                ),
                Text(
                  "Puts your own photos on clean white.",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ptstyle(size: 11, weight: 400, color: ch.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final disabled = onTap == null;
    final bg = filled ? ch.primary : ch.surfaceContainerHighest;
    final fg = filled ? ch.onPrimary : ch.onSurface;
    return Opacity(
      opacity: disabled ? 0.4 : 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ptstyle(size: 13, weight: 700, color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetTile extends StatelessWidget {
  const _SheetTile({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: ch.primary.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: ch.primary, size: 20),
      ),
      title: Text(label, style: ptstyle(size: 14, weight: 600, color: ch.onSurface)),
      onTap: onTap,
    );
  }
}

// =====================================================================
// Online search sheet — searches only on the explicit button tap, ticks
// results, and prepares the selected ones one after another.
// =====================================================================
class _OnlineSearchSheet extends StatefulWidget {
  const _OnlineSearchSheet({
    required this.brand,
    required this.model,
    required this.accent,
    required this.roomLeft,
    required this.onSearch,
    required this.alreadyAdded,
    required this.onPrepare,
  });

  final String brand;
  final String model;
  final Color accent;
  final int Function() roomLeft;
  final Future<
      ({
        bool ok,
        bool searchAvailable,
        List<PhotoSearchResult> results,
        String? message,
        bool tooMany,
      })> Function() onSearch;
  final bool Function(String id) alreadyAdded;
  final Future<({bool ok, String? message})> Function(PhotoSearchResult result)
      onPrepare;

  @override
  State<_OnlineSearchSheet> createState() => _OnlineSearchSheetState();
}

class _OnlineSearchSheetState extends State<_OnlineSearchSheet> {
  bool _searching = false;
  bool _searched = false;
  bool _adding = false;
  String? _note;
  List<PhotoSearchResult> _results = const [];
  final Set<String> _selected = {};

  Future<void> _runSearch() async {
    setState(() {
      _searching = true;
      _note = null;
    });
    final r = await widget.onSearch();
    if (!mounted) return;
    setState(() {
      _searching = false;
      _searched = true;
      _results = r.results;
      // When search is unavailable we simply show nothing extra (no error).
      _note = r.tooMany
          ? (r.message ?? "Too many searches. Please wait and try again.")
          : (r.ok ? r.message : (r.message ?? "Couldn't search right now."));
    });
  }

  Future<void> _addSelected() async {
    final picks = _results.where((x) => _selected.contains(x.id)).toList();
    if (picks.isEmpty) return;
    final room = widget.roomLeft();
    if (picks.length > room) {
      setState(() => _note = "You can add $room more. Untick some.");
      return;
    }
    setState(() => _adding = true);
    int added = 0;
    for (final r in picks) {
      final res = await widget.onPrepare(r);
      if (res.ok) {
        added++;
      } else if (mounted) {
        setState(() => _note = res.message ?? "One picture couldn't be added.");
      }
      if (!mounted) return;
    }
    if (!mounted) return;
    HapticFeedback.lightImpact();
    Navigator.pop(context);
    if (added == 0) return;
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final selectable = _results.where((x) => !widget.alreadyAdded(x.id)).length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Find pictures online",
                    style: ptstyle(size: 17, weight: 800, color: ch.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "${widget.brand} ${widget.model} · tick the ones that match the colour.",
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ptstyle(size: 12, weight: 400, color: ch.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _searching
                  ? const Center(child: CircularProgressIndicator())
                  : !_searched
                      ? _SearchCta(accent: widget.accent, onSearch: _runSearch)
                      : _results.isEmpty
                          ? _NoResults(note: _note)
                          : GridView.builder(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.8,
                              ),
                              itemCount: _results.length,
                              itemBuilder: (_, i) {
                                final r = _results[i];
                                final added = widget.alreadyAdded(r.id);
                                final picked = _selected.contains(r.id);
                                return _OnlineResultTile(
                                  result: r,
                                  added: added,
                                  picked: picked,
                                  accent: widget.accent,
                                  onTap: added
                                      ? null
                                      : () => setState(() {
                                            if (picked) {
                                              _selected.remove(r.id);
                                            } else {
                                              _selected.add(r.id);
                                            }
                                          }),
                                );
                              },
                            ),
            ),
            if (_note != null && _results.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _note!,
                  style: ptstyle(size: 11.5, weight: 400, color: ch.onSurfaceVariant),
                ),
              ),
            if (_searched && selectable > 0)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed:
                          _selected.isEmpty || _adding ? null : _addSelected,
                      child: _adding
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                valueColor: AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : Text(
                              _selected.isEmpty
                                  ? "Tick pictures to add"
                                  : "Add ${_selected.length} ${_selected.length == 1 ? "picture" : "pictures"}",
                              style: ptstyle(size: 14, weight: 700, color: Colors.white),
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchCta extends StatelessWidget {
  const _SearchCta({required this.accent, required this.onSearch});
  final Color accent;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.travel_explore_rounded, size: 46, color: accent),
            const SizedBox(height: 14),
            Text(
              "Search the web for this model",
              textAlign: TextAlign.center,
              style: ptstyle(size: 15, weight: 700, color: ch.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              "We'll look for matching pictures. Pick the ones with the right colour.",
              textAlign: TextAlign.center,
              style: ptstyle(size: 12, weight: 400, color: ch.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: onSearch,
              icon: const Icon(Icons.search_rounded, size: 18),
              label: Text("Search now", style: ptstyle(size: 14, weight: 700, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({this.note});
  final String? note;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_not_supported_outlined, size: 42, color: ch.onSurfaceVariant.withOpacity(0.5)),
            const SizedBox(height: 12),
            Text(
              note ?? "No pictures found. Try your own photo instead.",
              textAlign: TextAlign.center,
              style: ptstyle(size: 12.5, weight: 400, color: ch.onSurfaceVariant, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineResultTile extends StatelessWidget {
  const _OnlineResultTile({
    required this.result,
    required this.added,
    required this.picked,
    required this.accent,
    required this.onTap,
  });
  final PhotoSearchResult result;
  final bool added;
  final bool picked;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: picked ? accent : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _PhotoImage(url: result.thumbUrl, size: 200),
                    ),
                  ),
                ),
                if (added)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: ColoredBox(
                        color: Colors.black.withOpacity(0.5),
                        child: Center(
                          child: Text(
                            "Added",
                            style: ptstyle(size: 11, weight: 700, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Positioned(
                    right: 6,
                    top: 6,
                    child: AnimatedScale(
                      scale: picked ? 1 : 0.0,
                      duration: const Duration(milliseconds: 150),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            result.source.isEmpty ? "web" : result.source,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ptstyle(size: 10, weight: 400, color: ch.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
