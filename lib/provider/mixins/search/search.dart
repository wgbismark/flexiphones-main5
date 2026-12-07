import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flexiphones/helpers/api_helper.dart';
import 'package:flexiphones/models/search_products.dart';
import 'package:flexiphones/provider/provider_class.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

mixin Search on BaseNotifier {
  bool search = false;
  final searchController = TextEditingController();
  final rMinController = TextEditingController();
  final rMaxController = TextEditingController();
  Set<String> selectedDurations = {};

  List<SearchProduct> filteredProducts = [];
  List<String> recentSearches = [];
  bool searchingProduct = false;
  String locationS = "All";

  void toggleDuration(String duration) {
    if (selectedDurations.contains(duration)) {
      selectedDurations.remove(duration);
    } else {
      selectedDurations.add(duration);
    }

    notifyListeners();
  }

  void setSearchText(kw) {
    searchController.text = kw;
    notifyListeners();
    getFilteredProducts();
  }

  Timer? _debounce;

  /// Called on every keystroke in the search box. Refreshes the clear/search
  /// icon at once, then waits 300 ms after the last key before searching and
  /// cancels any previous in-flight request (doc "app_tips").
  void onSearchChanged() {
    notifyListeners();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), getFilteredProducts);
  }

  /// Clear the box and bring back the full list (empty q lists everything).
  void clearSearchController() {
    _debounce?.cancel();
    searchController.clear();
    rMinController.clear();
    rMaxController.clear();
    getFilteredProducts();
  }

  void enableSearching({bool? change}) {
    if (change != null) {
      search = change;
    } else {
      search = !search;
    }
    notifyListeners();
  }

  void onUpdateSearch() {
    notifyListeners();
  }

  List<String> get locations => [];
  // products
  //     .map((product) => product['store'])
  //     .fold<Map<int, Map>>({}, (map, store) {
  //       map[store['id']] = store; // overwrite duplicates by ID
  //       return map;
  //     })
  //     .values
  //     .map((e) => e["address"] as String)
  //     .toList();

  Future<void> getRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    recentSearches = prefs.getStringList("recent_search") ?? [];
    notifyListeners();
  }

  Future<void> addSearch(String query) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> searches = prefs.getStringList("recent_search") ?? [];

    // Remove if already exists to avoid duplicates
    searches.remove(query);

    // Insert at the beginning
    searches.insert(0, query);

    // Keep only the latest 10
    if (searches.length > 10) {
      searches = searches.sublist(0, 10);
    }

    await prefs.setStringList("recent_search", searches);
    await getRecentSearches();
  }

  Timer? srcT;
  // Cancels the request in flight when a new search starts, and a sequence
  // number so a slow earlier response can never overwrite a newer one.
  CancelToken? _searchCancel;
  int _searchSeq = 0;

  Future<void> getFilteredProducts() async {
    // Cancel whatever is in flight, then stamp this search as the latest.
    _searchCancel?.cancel("superseded");
    final cancel = CancelToken();
    _searchCancel = cancel;
    final seq = ++_searchSeq;

    searchingProduct = true;
    notifyListeners();
    final query = searchController.text.trim();

    final minText = rMinController.text.trim();
    final maxText = rMaxController.text.trim();

    int? min = int.tryParse(minText);
    int? max = int.tryParse(maxText);

    // Swap if min is greater than max
    if (min != null && max != null && min > max) {
      final temp = min;
      min = max;
      max = temp;
    }

    // Start building query parameters. The API's search param is `q`; an
    // empty `q` lists everything (doc), which is what we want when the box
    // is cleared.
    Map<String, String> params = {'q': query};

    if (min != null && min > 0) {
      params['min_price'] = min.toString();
    }
    if (max != null && max > 0) {
      params['max_price'] = max.toString();
    }

    params['per_page'] = "20";

    // A new search starts from page 1; the cursor is only ever used with
    // the same filters it came from.
    _searchParams = params;
    searchNextCursor = null;

    try {
      final response = await _searchRequest(params, cancelToken: cancel);
      if (seq != _searchSeq) return; // a newer search has started
      if (response.statusCode == 200) {
        final page = SearchResult.fromJson(response.data).data;
        filteredProducts = page.products;
        searchNextCursor = page.nextCursor;

        if (query.isNotEmpty) {
          srcT?.cancel();
          srcT = Timer(const Duration(seconds: 1), () => addSearch(query));
        }
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return; // superseded by a newer search
      debugPrint("!!! [getFilteredProducts] $e");
    } catch (e) {
      debugPrint("!!! [getFilteredProducts] $e");
    } finally {
      if (seq == _searchSeq) {
        searchingProduct = false;
        notifyListeners();
      }
    }
  }

  // Cursor paging for search: the next page reuses the exact filters of
  // the search that produced the cursor.
  Map<String, String> _searchParams = {};
  String? searchNextCursor;
  bool loadingMoreSearch = false;

  Future<Response> _searchRequest(
    Map<String, String> params, {
    CancelToken? cancelToken,
  }) {
    final uri = Uri.parse(
      ApiUrls.searchProducts,
    ).replace(queryParameters: params);
    return dio.get(
      uri.toString(),
      cancelToken: cancelToken,
      options: Options(
        headers: {
          "Content-Type": "application/json",
          if (userData?.token != null)
            'Authorization': 'Bearer ${userData?.token}',
        },
        validateStatus: (_) => true,
      ),
    );
  }

  /// Loads the next page of the current search (call near the list end).
  Future<void> loadMoreSearch() async {
    final cursor = searchNextCursor;
    if (cursor == null || loadingMoreSearch || searchingProduct) return;
    loadingMoreSearch = true;
    notifyListeners();
    try {
      final params = {..._searchParams, 'cursor': cursor};
      final response = await _searchRequest(params);
      if (response.statusCode == 200 && searchNextCursor == cursor) {
        final page = SearchResult.fromJson(response.data).data;
        filteredProducts = [...filteredProducts, ...page.products];
        searchNextCursor = page.nextCursor;
      }
    } catch (e) {
      debugPrint("!!! [loadMoreSearch] $e");
    } finally {
      loadingMoreSearch = false;
      notifyListeners();
    }
  }
}
