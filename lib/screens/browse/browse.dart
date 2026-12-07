import 'package:flexiphones/extensions/ui_values.dart';
import 'package:flexiphones/extensions/value_formating.dart';
import 'package:flexiphones/helpers/navigation_helper.dart';
import 'package:flexiphones/provider/provider_class.dart';
import 'package:flexiphones/screens/browse/sub_pages.dart/product_details.dart';
import 'package:flexiphones/screens/profile/vendor_ad.dart';
import 'package:flexiphones/screens/store/store.dart';
import 'package:flexiphones/shared_widgets/generalwidgets.dart';
import 'package:flexiphones/shared_widgets/input_field.dart';
import 'package:flexiphones/shared_widgets/loadingList.dart';
import 'package:flexiphones/shared_widgets/fade_slide_in.dart';
import 'package:flexiphones/shared_widgets/product_tile.dart';
import 'package:flexiphones/shared_widgets/space_divider.dart';
import 'package:flexiphones/shared_widgets/store_card.dart';
import 'package:flexiphones/shared_widgets/neu.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

class Browse extends StatefulWidget {
  const Browse({super.key});

  @override
  State<Browse> createState() => _BrowseState();
}

class _BrowseState extends State<Browse> with SingleTickerProviderStateMixin {
  TabController? tabController;
  @override
  void initState() {
    tabController = TabController(initialIndex: 0, length: 2, vsync: this);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final sharedProvider = Provider.of<SharedProvider>(context);
    var ch = Theme.of(context).colorScheme;
    return Scaffold(
      appBar:
          sharedProvider.userData == null
              ? null
              : AppBar(
                toolbarHeight: 40,
                leadingWidth: 80.w,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: TabBar(
                    dividerColor: Colors.transparent,
                    tabs: [
                      Tab(
                        child: Text(
                          'Devices',
                          style: ptstyle(size: 12, weight: 400),
                        ),
                      ),

                      Tab(
                        child: Text(
                          'Vendors',
                          style: ptstyle(size: 12, weight: 400),
                        ),
                      ),
                    ],
                    controller: tabController,
                  ),
                ),
              ),
      bottomNavigationBar:
          sharedProvider.refreshing_ ? LoadingListIndicator() : null,
      body: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child:
                sharedProvider.products.isEmpty ||
                        (!sharedProvider.vendorsLoadedOnce &&
                            sharedProvider.userData != null)
                    ? Padding(
                      padding: const EdgeInsets.only(top: 20.0),
                      child: ListView(
                        children: List.generate(
                          10,
                          (index) => PDShimmer(ch: ch),
                        ),
                      ),
                    )
                    : TabBarView(
                      controller: tabController,
                      physics:
                          sharedProvider.userData == null
                              ? const NeverScrollableScrollPhysics()
                              : null,

                      children: [
                        // Same card as Home; loads the next page near the end.
                        NotificationListener<ScrollNotification>(
                          onNotification: (n) {
                            if (n.metrics.axis == Axis.vertical &&
                                n.metrics.extentAfter < 500 &&
                                sharedProvider.pNextPAGE != null &&
                                !sharedProvider.loadingProducts) {
                              sharedProvider.getProducts(
                                context,
                                refresh: false,
                                next: true,
                              );
                            }
                            return false;
                          },
                          child: GridView.builder(
                            controller: sharedProvider.listScrollControllerP,
                            padding: EdgeInsets.fromLTRB(
                              6,
                              sharedProvider.userData == null ? 10 : 16,
                              6,
                              40,
                            ),
                            gridDelegate: productGridDelegate,
                            itemCount: sharedProvider.products.length,
                            itemBuilder: (context, index) {
                              final product = sharedProvider.products[index];
                              return FadeSlideIn(
                                key: ValueKey("b-${product.id}"),
                                delay: Duration(milliseconds: 40 * (index % 6)),
                                child: ProductTile(
                                  product: product,
                                  isFavorite: sharedProvider.isFavorite(
                                    product.id,
                                  ),
                                  onFavorite:
                                      sharedProvider.userData == null
                                          ? null
                                          : () => sharedProvider.toggleFavorite(
                                            context,
                                            product,
                                          ),
                                  onTap: () {
                                    sharedProvider.getProductDetails(
                                      product.id,
                                      context,
                                    );
                                    NavigationHelper.push(
                                      context,
                                      ProductDetailsPage(productId: product.id),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                        // Vendors: search a shop by name + filter by region,
                        // then the list (loads the next page near the end).
                        _VendorsTab(provider: sharedProvider),
                      ],
                    ),
          ),

          AnimatedSwitcher(
            duration: Duration(milliseconds: 400),

            child:
                sharedProvider.adSeenThisWeek
                    ? SizedBox.shrink()
                    : VendorBanner(
                      title: 'Earn more as a FlexiPhones vendor',
                      subtitle:
                          'List your devices, offer flexible payment plans, and connect with buyers ready to purchase. Our platform helps vendors increase sales while keeping transactions simple.',
                      close: () async => await sharedProvider.markAdAsShown(),
                    ),
          ),
        ],
      ),
    );
  }
}

/// The Vendors tab: a search box to find a shop by name, region filter
/// chips, then the list of shops. Empty query/region lists everything;
/// clearing the box brings the full list back.
class _VendorsTab extends StatelessWidget {
  const _VendorsTab({required this.provider});
  final SharedProvider provider;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final hasQuery = provider.vendorSearchController.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search a shop by name.
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
          child: SizedBox(
            height: 46,
            child: FilledInput(
              label: "",
              hintText: "Search a shop",
              controller: provider.vendorSearchController,
              prefixIcon: Icons.search_rounded,
              suffixIcon:
                  hasQuery
                      ? IconButton(
                        splashRadius: 18,
                        onPressed: () => provider.clearVendorSearch(),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                      : null,
              onChange: (v) => provider.onVendorSearchChanged(v),
            ),
          ),
        ),

        // Filter by region.
        if (provider.vendorRegions.isNotEmpty)
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 2),
              physics: const BouncingScrollPhysics(),
              children: [
                _RegionChip(
                  label: "All",
                  selected: provider.vendorRegion == null,
                  onTap: () => provider.setVendorRegion(null),
                ),
                for (final r in provider.vendorRegions)
                  _RegionChip(
                    label: r,
                    selected: provider.vendorRegion == r,
                    onTap: () => provider.setVendorRegion(r),
                  ),
              ],
            ),
          ),

        // List / loader / empty state, with a soft cross-fade between them.
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            switchInCurve: Curves.easeOut,
            child:
                provider.searchingVendors && provider.vendors.isEmpty
                    ? const Center(
                      key: ValueKey('v-load'),
                      child: CircularProgressIndicator(),
                    )
                    : provider.vendors.isEmpty
                    ? Center(
                      key: const ValueKey('v-empty'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.storefront_outlined,
                            size: 42,
                            color: ch.onSurfaceVariant.withOpacity(0.3),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "No shops found",
                            style: ptstyle(
                              size: 13,
                              weight: 600,
                              color: ch.onSurfaceVariant.withOpacity(0.6),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hasQuery || provider.vendorRegion != null
                                ? "Try another name or region."
                                : "Please check back soon.",
                            style: ptstyle(
                              size: 11,
                              weight: 400,
                              color: ch.onSurfaceVariant.withOpacity(0.5),
                            ),
                          ),
                        ],
                      ),
                    )
                    : NotificationListener<ScrollNotification>(
                      key: const ValueKey('v-list'),
                      onNotification: (n) {
                        if (n.metrics.axis == Axis.vertical &&
                            n.metrics.extentAfter < 400 &&
                            provider.vNextPAGE != null &&
                            !provider.refreshing_) {
                          provider.moreData(
                            type: RefreshParam.vendors,
                            context: context,
                          );
                        }
                        return false;
                      },
                      child: ListView.builder(
                        controller: provider.listScrollControllerV,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(6, 8, 6, 40),
                        itemCount: provider.vendors.length + 1,
                        itemBuilder: (context, index) {
                          if (index == provider.vendors.length) {
                            // Footer: a spinner only while the next page loads.
                            return (provider.refreshing_ &&
                                    provider.vNextPAGE != null)
                                ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 18),
                                  child: Center(
                                    child: SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  ),
                                )
                                : const SizedBox(height: 24);
                          }
                          final store = provider.vendors[index];
                          return FadeSlideIn(
                            key: ValueKey('v-${store.id}'),
                            delay: Duration(milliseconds: 30 * (index % 8)),
                            child: StoreCard(
                              name: store.name,
                              image: store.image ?? "",
                              address: store.location,
                              state: store.status,
                              locations: store.branchCount + 1,
                              closing: store.closingTime?.toAmPm() ?? "N/A",
                              onPressed: () async {
                                await provider.getVendorDetails(store.id);
                                if (!context.mounted) return;
                                NavigationHelper.push(
                                  context,
                                  StoreInfoPage(store_id: store.id),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
          ),
        ),
      ],
    );
  }
}

/// A pill the user taps to filter shops by region. Blue when selected.
class _RegionChip extends StatelessWidget {
  const _RegionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? Neu.blue : ch.surfaceContainerLow,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            label,
            style: ptstyle(
              size: 12,
              weight: selected ? 600 : 400,
              color: selected ? Colors.white : ch.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class PDShimmer extends StatelessWidget {
  const PDShimmer({super.key, required this.ch});

  final ColorScheme ch;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      margin: EdgeInsets.only(right: 10),
      child: Column(
        children: [
          Shimmer.fromColors(
            period: Duration(milliseconds: 1000),
            baseColor: ch.primaryFixed.withOpacity(0.1),
            highlightColor: ch.primaryFixed.withOpacity(0.3),
            child: Row(
              children: [
                // Image Placeholder
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Neu.card(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(height: 10),

                // Title + Price
                Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 10, width: 200, color: Colors.white),
                      const SizedBox(height: 10),
                      Container(height: 10, width: 150, color: Colors.white),

                      const SizedBox(height: 10),
                      Container(height: 10, width: 150, color: Colors.white),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SDivider(),
        ],
      ),
    );
  }
}