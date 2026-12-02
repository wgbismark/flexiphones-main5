// Models for the agent "product photos" feature (doc: "FlexiPhones agent
// app: product photos"). A device's pictures can come from three places —
// ready-made library pictures, an online search, or the agent's own camera
// / gallery — mixed up to 8, the first being the main one.

/// How a chosen/prepared photo was sourced. Needed so "Use original" can
/// re-prepare the same source with the background kept.
enum PhotoSourceKind { own, library, web }

/// A ready-made library picture for a model (`GET /partner/stock/photos`).
class SuggestedPhoto {
  final int id;
  final String url;
  const SuggestedPhoto({required this.id, required this.url});

  factory SuggestedPhoto.fromJson(Map json) => SuggestedPhoto(
        id: int.tryParse("${json['id'] ?? ''}") ?? 0,
        url: "${json['url'] ?? ''}",
      );
}

/// One online search result (`POST /partner/stock/photos/search`).
/// [id] is a ~40-char opaque string passed back as `web_id` on prepare.
class PhotoSearchResult {
  final String id;
  final String thumbUrl;
  final String source;
  const PhotoSearchResult({
    required this.id,
    required this.thumbUrl,
    required this.source,
  });

  factory PhotoSearchResult.fromJson(Map json) => PhotoSearchResult(
        id: "${json['id'] ?? ''}",
        thumbUrl: "${json['thumb_url'] ?? ''}",
        source: "${json['source'] ?? ''}",
      );
}

/// What the current model / server allows, from the photos + form responses.
class PhotoFeatures {
  final bool searchAvailable;
  final bool backgroundRemovalAvailable;
  final int maxPhotos;
  final int photoMaxKb;

  const PhotoFeatures({
    this.searchAvailable = false,
    this.backgroundRemovalAvailable = false,
    this.maxPhotos = 8,
    this.photoMaxKb = 2048,
  });

  factory PhotoFeatures.fromJson(Map json) => PhotoFeatures(
        searchAvailable: _boolish(json['search_available']),
        backgroundRemovalAvailable:
            _boolish(json['background_removal_available']),
        maxPhotos: int.tryParse("${json['max_photos'] ?? ''}") ?? 8,
        photoMaxKb: int.tryParse("${json['photo_max_kb'] ?? ''}") ?? 2048,
      );

  static bool _boolish(dynamic v) =>
      v == true || v == 1 || "$v" == "1" || "$v" == "true";
}

/// A photo the agent has chosen and the server has prepared. Carries the
/// `token` sent on save and the `preview_url` shown in the UI, plus enough
/// of the original source to re-prepare it ("Use original" keeps the
/// background instead of removing it).
class ChosenPhoto {
  final PhotoSourceKind kind;
  String token;
  String previewUrl;
  bool backgroundRemoved;

  /// Re-prepare inputs. Own photo keeps its local [filePath]; a library or
  /// web picture keeps its id plus the brand/model it was prepared for.
  final String? filePath;
  final int? libraryId;
  final String? webId;
  final String brand;
  final String model;

  /// True while this one is being (re)prepared — for a per-tile spinner.
  bool busy;

  ChosenPhoto({
    required this.kind,
    required this.token,
    required this.previewUrl,
    required this.backgroundRemoved,
    required this.brand,
    required this.model,
    this.filePath,
    this.libraryId,
    this.webId,
    this.busy = false,
  });

  /// A stable key for this choice regardless of re-prepares, so the same
  /// library/web picture is only added once.
  String get sourceKey {
    switch (kind) {
      case PhotoSourceKind.own:
        return "own:$filePath";
      case PhotoSourceKind.library:
        return "lib:$libraryId";
      case PhotoSourceKind.web:
        return "web:$webId";
    }
  }
}
