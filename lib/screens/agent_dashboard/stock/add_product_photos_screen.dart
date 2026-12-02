import 'dart:async';

import 'package:flexiphones/screens/agent_dashboard/stock/product_photo_picker.dart';
import 'package:flexiphones/shared_widgets/generalwidgets.dart';
import 'package:flexiphones/shared_widgets/input_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A standalone home for the product-photo picker. The agent types a brand
/// and model, then builds the device's photo set (ready-made, online or
/// their own). Tapping "Use these photos" returns the ordered `photo_tokens`
/// — exactly what the save-device call sends. This is also the reference for
/// embedding [ProductPhotoPicker] inside the full add/edit-device form.
class AddProductPhotosScreen extends StatefulWidget {
  const AddProductPhotosScreen({
    super.key,
    this.initialBrand = "",
    this.initialModel = "",
  });

  final String initialBrand;
  final String initialModel;

  @override
  State<AddProductPhotosScreen> createState() => _AddProductPhotosScreenState();
}

class _AddProductPhotosScreenState extends State<AddProductPhotosScreen> {
  final _controller = ProductPhotoController();
  late final TextEditingController _brand =
      TextEditingController(text: widget.initialBrand);
  late final TextEditingController _model =
      TextEditingController(text: widget.initialModel);

  // Debounced copies the picker actually reads, so we don't hit the photos
  // endpoint on every keystroke — only once typing settles.
  String _brandLive = "";
  String _modelLive = "";
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _brandLive = widget.initialBrand;
    _modelLive = widget.initialModel;
    _controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_rebuild);
    _controller.dispose();
    _brand.dispose();
    _model.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onFieldChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _brandLive = _brand.text.trim();
        _modelLive = _model.text.trim();
      });
    });
  }

  void _done() {
    HapticFeedback.lightImpact();
    Navigator.pop(context, _controller.tokens);
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final count = _controller.count;

    return Scaffold(
      backgroundColor: ch.surface,
      appBar: AppBar(
        backgroundColor: ch.surface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        title: Text(
          "Product photos",
          style: ptstyle(size: 17, weight: 700, color: ch.onSurface),
        ),
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Text(
                "Which phone?",
                style: ptstyle(size: 16, weight: 800, color: ch.onSurface)
                    .copyWith(letterSpacing: -0.3),
              ),
              const SizedBox(height: 2),
              Text(
                "Pictures are matched to the brand and model.",
                style: ptstyle(size: 11.5, weight: 400, color: ch.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: OutlineInput(
                      label: "Brand",
                      hintText: "Samsung",
                      controller: _brand,
                      onchange: (_) => _onFieldChanged(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlineInput(
                      label: "Model",
                      hintText: "Galaxy A27",
                      controller: _model,
                      onchange: (_) => _onFieldChanged(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Divider(height: 1, color: ch.onSurfaceVariant.withOpacity(0.12)),
              const SizedBox(height: 20),
              ProductPhotoPicker(
                controller: _controller,
                brand: _brandLive,
                model: _modelLive,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        offset: count == 0 ? const Offset(0, 1) : Offset.zero,
        child: count == 0
            ? const SizedBox.shrink()
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: SizedBox(
                    height: 52,
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _done,
                      child: Text(
                        "Use ${count == 1 ? "this photo" : "these $count photos"}",
                        style: ptstyle(size: 15, weight: 700, color: ch.onPrimary),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
