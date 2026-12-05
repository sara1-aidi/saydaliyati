import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/geocoding.dart';
import '../../l10n/app_strings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_history_provider.dart';
import '../../widgets/form_widgets.dart';
import '../../widgets/recent_searches.dart';

/// Algiers: where the map opens when the user has no saved address yet.
const _defaultCenter = LatLng(36.7538, 3.0588);

/// Move the map under the pin, search a place, or use the GPS.
/// The address text is filled from the map and can be edited. Returns true when saved.
class AddressPickerScreen extends ConsumerStatefulWidget {
  const AddressPickerScreen({super.key});

  @override
  ConsumerState<AddressPickerScreen> createState() =>
      _AddressPickerScreenState();
}

class _AddressPickerScreenState extends ConsumerState<AddressPickerScreen> {
  final _map = MapController();
  final _address = TextEditingController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  late LatLng _center;
  Timer? _debounce;
  int _lookupId = 0; // ignore answers to older lookups
  bool _lookingUp = false;
  bool _locating = false;
  bool _searching = false;
  bool _saving = false;
  List<Place> _results = const [];

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider);
    if (user != null && user.hasLocation) {
      _center = LatLng(user.latitude!, user.longitude!);
      _address.text = user.address;
    } else {
      _center = _defaultCenter;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _map.dispose();
    _address.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------- map moves
  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    _center = camera.center;
    // Wait until the map stops moving (Nominatim allows 1 request / second).
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), _lookupAddress);
  }

  Future<void> _lookupAddress() async {
    final id = ++_lookupId;
    setState(() => _lookingUp = true);
    final text = await Geocoding.reverse(_center);
    if (!mounted || id != _lookupId) return;
    setState(() {
      _lookingUp = false;
      if (text != null) _address.text = text;
    });
  }

  void _moveTo(LatLng point, {double zoom = 17}) {
    _map.move(point, zoom);
    _center = point;
  }

  // ------------------------------------------------------------ my location
  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _snack('Turn on location (GPS) on your device, then try again.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return _snack(
            'Location is blocked for this app. Allow it in the settings.');
      }
      if (permission == LocationPermission.denied) {
        return _snack(
            'Location permission denied. Move the map to your address.');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      _moveTo(LatLng(pos.latitude, pos.longitude));
    } on TimeoutException {
      _snack('Could not find your position. Move the map to your address.');
    } on MissingPluginException {
      // e.g. Linux desktop: the geolocator plugin has no implementation there.
      _snack('Location is not available on this device. Move the map instead.');
    } catch (_) {
      _snack('Could not get your location. Move the map to your address.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  // ----------------------------------------------------------------- search
  Future<void> _runSearch() async {
    final q = _search.text.trim();
    if (q.length < 3) return;
    FocusScope.of(context).unfocus();
    ref.read(searchHistoryProvider(SearchKind.places).notifier).add(q);
    setState(() => _searching = true);
    final results = await Geocoding.search(q);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = results;
    });
    if (results.isEmpty) _snack('No place found for "$q".');
  }

  void _useRecentSearch(String term) {
    _search.text = term;
    _runSearch();
  }

  void _pickResult(Place place) {
    setState(() => _results = const []);
    _search.clear();
    _moveTo(place.point);
  }

  // ------------------------------------------------------------------- save
  Future<void> _save() async {
    final text = _address.text.trim();
    if (text.length < 3) return _snack('Enter your address.', error: true);
    setState(() => _saving = true);
    try {
      await ref
          .read(authProvider.notifier)
          .updateAddress(text, _center.latitude, _center.longitude);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      _snack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String text, {bool error = false}) {
    if (mounted) showAppSnackBar(context, text, error: error);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.read(authProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery address',
            style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: context.colors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: (user?.hasLocation ?? false) ? 17 : 13,
                    minZoom: 4,
                    maxZoom: 19,
                    onPositionChanged: _onPositionChanged,
                    onTap: (_, point) => _moveTo(point, zoom: _map.camera.zoom),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'dz.saydaliyati.app',
                      maxZoom: 19,
                    ),
                    // Required by the OpenStreetMap tile usage policy.
                    SimpleAttributionLayer.singleLink(
                      text: '© OpenStreetMap contributors',
                      alignment: Alignment.bottomLeft,
                    ),
                  ],
                ),
                // Fixed pin in the middle: its tip marks the chosen point.
                const IgnorePointer(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 46),
                      child: Icon(Icons.location_on_rounded,
                          size: 50,
                          color: AppColors.danger,
                          shadows: [
                            Shadow(color: Color(0x55000000), blurRadius: 8)
                          ]),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  top: 12,
                  child: _SearchBox(
                    controller: _search,
                    focusNode: _searchFocus,
                    onRecentSearch: _useRecentSearch,
                    searching: _searching,
                    results: _results,
                    onSubmit: _runSearch,
                    onPick: _pickResult,
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 28,
                  child: FloatingActionButton.small(
                    heroTag: 'my-location',
                    tooltip: 'Use my location',
                    backgroundColor: context.colors.surface,
                    foregroundColor: AppColors.primary,
                    onPressed: _locating ? null : _useMyLocation,
                    child: _locating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.2, color: AppColors.primary),
                          )
                        : const Icon(Icons.my_location_rounded),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            decoration: BoxDecoration(
              color: context.colors.surface,
              boxShadow: AppShadows.bar,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Text('Address',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15)),
                      const Spacer(),
                      if (_lookingUp)
                        Text('Finding address…',
                            style: TextStyle(
                                color: context.colors.muted, fontSize: 12.5)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                      'Move the map to place the pin, then add details if needed.',
                      style: TextStyle(
                          color: context.colors.muted, fontSize: 12.5)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _address,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 250,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: appInputDecoration(
                        context, 'Street, building, floor…',
                        icon: Icons.home_outlined),
                  ),
                  const SizedBox(height: 6),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: buttonChild(_saving, 'Save address'),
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

class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.focusNode,
    required this.onRecentSearch,
    required this.searching,
    required this.results,
    required this.onSubmit,
    required this.onPick,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onRecentSearch;
  final bool searching;
  final List<Place> results;
  final VoidCallback onSubmit;
  final ValueChanged<Place> onPick;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.surface,
      elevation: 3,
      shadowColor: const Color(0x3314302A),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              hintText: context.l10n.searchPlaceHint,
              prefixIcon:
                  Icon(Icons.search_rounded, color: context.colors.muted),
              suffixIcon: searching
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: AppColors.primary),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded),
                      color: AppColors.primary,
                      onPressed: onSubmit,
                    ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 15),
            ),
          ),
          // Recent place searches while the empty field has the focus.
          ListenableBuilder(
            listenable: Listenable.merge([focusNode, controller]),
            builder: (context, _) =>
                focusNode.hasFocus && controller.text.isEmpty && results.isEmpty
                    ? RecentSearches(
                        kind: SearchKind.places,
                        onSelect: onRecentSearch,
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      )
                    : const SizedBox.shrink(),
          ),
          if (results.isNotEmpty) ...[
            Divider(height: 1, color: context.colors.border),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: results.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: context.colors.border),
                itemBuilder: (_, i) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_outlined,
                      color: AppColors.primary),
                  title: Text(results[i].label,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => onPick(results[i]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
