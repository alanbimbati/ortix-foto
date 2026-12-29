import 'package:aves/model/filters/filters.dart';
import 'package:aves/model/settings/modules/history.dart';
import 'package:aves_model/aves_model.dart';

mixin PrivacySettings on SettingsAccess, HistorySettings {
  // cartelle da leggere oltre a DCIM e Pictures
  List<String> get extraFolders => List.of(getStringList(SettingKeys.extraFoldersKey) ?? const []);

  set extraFolders(List<String> newValue) => set(SettingKeys.extraFoldersKey, newValue);

  // spostamenti: la conferma compare la prima volta, o sempre se l'utente lo chiede

  bool get confirmEveryMove => getBool(SettingKeys.confirmEveryMoveKey) ?? false;

  set confirmEveryMove(bool newValue) => set(SettingKeys.confirmEveryMoveKey, newValue);

  bool get moveExplained => getBool(SettingKeys.moveExplainedKey) ?? false;

  set moveExplained(bool newValue) => set(SettingKeys.moveExplainedKey, newValue);

  // detto almeno una volta che uscendo da una cartella sincronizzata la foto sparisce dagli altri dispositivi
  bool get syncMoveExplained => getBool(SettingKeys.syncMoveExplainedKey) ?? false;

  set syncMoveExplained(bool newValue) => set(SettingKeys.syncMoveExplainedKey, newValue);

  bool get mediaManagementOffered => getBool(SettingKeys.mediaManagementOfferedKey) ?? false;

  set mediaManagementOffered(bool newValue) => set(SettingKeys.mediaManagementOfferedKey, newValue);

  Set<CollectionFilter> get hiddenFilters => (getStringList(SettingKeys.hiddenFiltersKey) ?? []).map(CollectionFilter.fromJson).nonNulls.toSet();

  set hiddenFilters(Set<CollectionFilter> newValue) => set(SettingKeys.hiddenFiltersKey, newValue.map((filter) => filter.toJsonString()).toList());

  void changeFilterVisibility(Set<CollectionFilter> filters, bool visible) {
    final _deactivatedHiddenFilters = deactivatedHiddenFilters;
    final _hiddenFilters = hiddenFilters;

    _deactivatedHiddenFilters.removeAll(filters);
    if (visible) {
      _hiddenFilters.removeAll(filters);
    } else {
      _hiddenFilters.addAll(filters);
      searchHistory = searchHistory..removeWhere(filters.contains);
    }

    deactivatedHiddenFilters = _deactivatedHiddenFilters;
    hiddenFilters = _hiddenFilters;
  }

  Set<CollectionFilter> get deactivatedHiddenFilters => (getStringList(SettingKeys.deactivatedHiddenFiltersKey) ?? []).map(CollectionFilter.fromJson).nonNulls.toSet();

  set deactivatedHiddenFilters(Set<CollectionFilter> newValue) => set(SettingKeys.deactivatedHiddenFiltersKey, newValue.map((filter) => filter.toJsonString()).toList());

  void activateHiddenFilter(CollectionFilter filter, bool active) {
    final _deactivatedHiddenFilters = deactivatedHiddenFilters;
    final _hiddenFilters = hiddenFilters;

    if (active) {
      _deactivatedHiddenFilters.remove(filter);
      _hiddenFilters.add(filter);
      searchHistory = searchHistory..remove(filter);
    } else {
      _deactivatedHiddenFilters.add(filter);
      _hiddenFilters.remove(filter);
    }

    deactivatedHiddenFilters = _deactivatedHiddenFilters;
    hiddenFilters = _hiddenFilters;
  }
}
