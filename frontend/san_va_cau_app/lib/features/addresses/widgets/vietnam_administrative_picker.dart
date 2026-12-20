import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/vietnam_address_api.dart';

class VietnamAdministrativeSelection {
  const VietnamAdministrativeSelection({this.provinceName, this.communeName});

  final String? provinceName;
  final String? communeName;

  bool get isComplete =>
      (provinceName?.trim().isNotEmpty ?? false) &&
      (communeName?.trim().isNotEmpty ?? false);
}

/// Reusable 2-tier Vietnam administrative selector (Tỉnh/Thành phố -> Phường/Xã)
/// powered by `https://production.cas.so/address-kit/latest`.
class VietnamAdministrativeFields extends StatefulWidget {
  const VietnamAdministrativeFields({
    super.key,
    required this.onChanged,
    this.vietnamAddressApi,
    this.initialProvinceName,
    this.initialCommuneName,
  });

  final VietnamAddressApi? vietnamAddressApi;
  final String? initialProvinceName;
  final String? initialCommuneName;
  final ValueChanged<VietnamAdministrativeSelection> onChanged;

  @override
  State<VietnamAdministrativeFields> createState() =>
      _VietnamAdministrativeFieldsState();
}

class _VietnamAdministrativeFieldsState
    extends State<VietnamAdministrativeFields> {
  VietnamAddressApi? _api;
  List<VietnamProvince>? _provinces;
  List<VietnamCommune>? _communes;
  VietnamProvince? _selectedProvince;
  VietnamCommune? _selectedCommune;
  String? _provinceLabel;
  String? _communeLabel;
  bool _isLoadingProvinces = false;
  bool _isLoadingCommunes = false;

  VietnamAddressApi get _addressApi =>
      _api ??= widget.vietnamAddressApi ?? VietnamAddressApi();

  @override
  void initState() {
    super.initState();
    _provinceLabel = widget.initialProvinceName?.trim().isEmpty == true
        ? null
        : widget.initialProvinceName?.trim();
    _communeLabel = widget.initialCommuneName?.trim().isEmpty == true
        ? null
        : widget.initialCommuneName?.trim();
  }

  void _emitChange() {
    widget.onChanged(
      VietnamAdministrativeSelection(
        provinceName: _provinceLabel,
        communeName: _communeLabel,
      ),
    );
  }

  Future<void> _pickProvince() async {
    if (_isLoadingProvinces) return;
    var provinces = _provinces;
    if (provinces == null || provinces.isEmpty) {
      setState(() => _isLoadingProvinces = true);
      try {
        provinces = await _addressApi.getProvinces();
        if (mounted) setState(() => _provinces = provinces);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Không thể tải danh sách Tỉnh/Thành phố'),
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _isLoadingProvinces = false);
      }
    }
    if (!mounted || provinces.isEmpty) return;

    final picked = await _showSearchPickerModal<VietnamProvince>(
      context: context,
      title: 'Chọn Tỉnh / Thành phố',
      hintText: 'Tìm tỉnh, thành phố...',
      items: provinces,
      labelOf: (item) => item.name,
      selectedCheck: (item) =>
          item.code == _selectedProvince?.code || item.name == _provinceLabel,
    );
    if (picked == null || !mounted) return;

    if (picked.code != _selectedProvince?.code ||
        picked.name != _provinceLabel) {
      setState(() {
        _selectedProvince = picked;
        _provinceLabel = picked.name;
        _selectedCommune = null;
        _communeLabel = null;
        _communes = null;
      });
      _emitChange();
      await _loadCommunesForProvince(picked.code);
    }
  }

  Future<void> _loadCommunesForProvince(String provinceCode) async {
    setState(() => _isLoadingCommunes = true);
    try {
      final communes = await _addressApi.getCommunes(provinceCode);
      if (mounted && _selectedProvince?.code == provinceCode) {
        setState(() => _communes = communes);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể tải danh sách Phường/Xã')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingCommunes = false);
    }
  }

  Future<void> _pickCommune() async {
    var province = _selectedProvince;
    if (province == null && _provinceLabel != null) {
      // Attempt to resolve province code by name when editing a prefilled address.
      try {
        final provinces = _provinces ?? await _addressApi.getProvinces();
        _provinces = provinces;
        for (final candidate in provinces) {
          if (candidate.name == _provinceLabel) {
            province = candidate;
            _selectedProvince = candidate;
            break;
          }
        }
      } catch (_) {
        // Ignore lookup error; handled below.
      }
    }

    if (province == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng chọn Tỉnh/Thành phố trước')),
        );
      }
      return;
    }

    if (_isLoadingCommunes) return;
    var communes = _communes;
    if (communes == null || communes.isEmpty) {
      await _loadCommunesForProvince(province.code);
      communes = _communes;
    }
    if (!mounted || communes == null || communes.isEmpty) return;

    final picked = await _showSearchPickerModal<VietnamCommune>(
      context: context,
      title: 'Chọn Phường / Xã',
      hintText: 'Tìm phường, xã...',
      items: communes,
      labelOf: (item) => item.name,
      selectedCheck: (item) =>
          item.code == _selectedCommune?.code || item.name == _communeLabel,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCommune = picked;
        _communeLabel = picked.name;
      });
      _emitChange();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _VietnamSelectTile(
          label: 'Tỉnh / Thành phố',
          value: _provinceLabel,
          isLoading: _isLoadingProvinces,
          icon: Icons.map_outlined,
          onTap: _pickProvince,
        ),
        const SizedBox(height: 10),
        _VietnamSelectTile(
          label: 'Phường / Xã',
          value: _communeLabel,
          isLoading: _isLoadingCommunes,
          icon: Icons.location_city_outlined,
          onTap: _pickCommune,
        ),
      ],
    );
  }
}

Future<T?> _showSearchPickerModal<T>({
  required BuildContext context,
  required String title,
  required String hintText,
  required List<T> items,
  required String Function(T item) labelOf,
  required bool Function(T item) selectedCheck,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (modalContext) {
      var searchQuery = '';
      return StatefulBuilder(
        builder: (context, setModalState) {
          final filtered = searchQuery.isEmpty
              ? items
              : items
                    .where(
                      (item) =>
                          labelOf(item)
                              .toLowerCase()
                              .contains(searchQuery.toLowerCase()),
                    )
                    .toList();

          return SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.72,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderMuted,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(modalContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    onChanged: (value) =>
                        setModalState(() => searchQuery = value.trim()),
                    decoration: InputDecoration(
                      hintText: hintText,
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: AppColors.surfaceMuted,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('Không tìm thấy kết quả'))
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            final selected = selectedCheck(item);
                            return ListTile(
                              title: Text(
                                labelOf(item),
                                style: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              trailing: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: AppColors.primary,
                                    )
                                  : null,
                              onTap: () => Navigator.of(modalContext).pop(item),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _VietnamSelectTile extends StatelessWidget {
  const _VietnamSelectTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.value,
    this.isLoading = false,
  });

  final String label;
  final String? value;
  final IconData icon;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.trim().isNotEmpty;
    return Material(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: hasValue ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasValue ? value! : 'Chạm để chọn',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: hasValue
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: hasValue
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
