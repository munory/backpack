import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get navInventory;

  /// No description provided for @navTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get navTrips;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @nOfM.
  ///
  /// In en, this message translates to:
  /// **'{n} of {m}'**
  String nOfM(int n, int m);

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemCount(int count);

  /// No description provided for @categoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category} other{{count} categories}}'**
  String categoryCount(int count);

  /// No description provided for @quantitySuffix.
  ///
  /// In en, this message translates to:
  /// **'(×{n})'**
  String quantitySuffix(int n);

  /// No description provided for @copyWord.
  ///
  /// In en, this message translates to:
  /// **'copy'**
  String get copyWord;

  /// No description provided for @conditionReady.
  ///
  /// In en, this message translates to:
  /// **'Trail-ready'**
  String get conditionReady;

  /// No description provided for @conditionNeedsRepair.
  ///
  /// In en, this message translates to:
  /// **'Needs repair'**
  String get conditionNeedsRepair;

  /// No description provided for @conditionReplace.
  ///
  /// In en, this message translates to:
  /// **'Needs replacing'**
  String get conditionReplace;

  /// No description provided for @packFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get packFood;

  /// No description provided for @packGear.
  ///
  /// In en, this message translates to:
  /// **'Gear'**
  String get packGear;

  /// No description provided for @packWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get packWater;

  /// No description provided for @seedPacks.
  ///
  /// In en, this message translates to:
  /// **'Packs'**
  String get seedPacks;

  /// No description provided for @seedSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep system'**
  String get seedSleep;

  /// No description provided for @seedKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get seedKitchen;

  /// No description provided for @seedClothing.
  ///
  /// In en, this message translates to:
  /// **'Clothing'**
  String get seedClothing;

  /// No description provided for @uncategorized.
  ///
  /// In en, this message translates to:
  /// **'Unsorted'**
  String get uncategorized;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get draft;

  /// No description provided for @categoryHasChildren.
  ///
  /// In en, this message translates to:
  /// **'Delete or move its subcategories first — this category still has some.'**
  String get categoryHasChildren;

  /// No description provided for @categoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get categoryEmpty;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @takeN.
  ///
  /// In en, this message translates to:
  /// **'Take {n}'**
  String takeN(int n);

  /// No description provided for @categoryNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a category name'**
  String get categoryNameRequired;

  /// No description provided for @categoryNameTaken.
  ///
  /// In en, this message translates to:
  /// **'There\'s already a category called “{name}”'**
  String categoryNameTaken(String name);

  /// No description provided for @subcategoryNameTaken.
  ///
  /// In en, this message translates to:
  /// **'“{parent}” already has a subcategory called “{name}”'**
  String subcategoryNameTaken(String name, String parent);

  /// No description provided for @noCategoriesYetInfo.
  ///
  /// In en, this message translates to:
  /// **'There are no categories yet — create one first, and you can then make it the parent of new ones.'**
  String get noCategoriesYetInfo;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @editCategory.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get editCategory;

  /// No description provided for @categoryName.
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get categoryName;

  /// No description provided for @parentCategory.
  ///
  /// In en, this message translates to:
  /// **'Parent category'**
  String get parentCategory;

  /// No description provided for @noParent.
  ///
  /// In en, this message translates to:
  /// **'None (top-level category)'**
  String get noParent;

  /// No description provided for @section.
  ///
  /// In en, this message translates to:
  /// **'Section'**
  String get section;

  /// No description provided for @icon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get icon;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @itemNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an item name'**
  String get itemNameRequired;

  /// No description provided for @itemNameExistsIn.
  ///
  /// In en, this message translates to:
  /// **'Already in “{category}”'**
  String itemNameExistsIn(String category);

  /// No description provided for @itemNameExists.
  ///
  /// In en, this message translates to:
  /// **'You already have this item'**
  String get itemNameExists;

  /// No description provided for @weightRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a weight'**
  String get weightRequired;

  /// No description provided for @editItem.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get editItem;

  /// No description provided for @itemName.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get itemName;

  /// No description provided for @weight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weight;

  /// No description provided for @unitG.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get unitG;

  /// No description provided for @unitOz.
  ///
  /// In en, this message translates to:
  /// **'oz'**
  String get unitOz;

  /// No description provided for @unitKg.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get unitKg;

  /// No description provided for @unitLb.
  ///
  /// In en, this message translates to:
  /// **'lb'**
  String get unitLb;

  /// No description provided for @weightUnits.
  ///
  /// In en, this message translates to:
  /// **'Weight units'**
  String get weightUnits;

  /// No description provided for @unitsMetric.
  ///
  /// In en, this message translates to:
  /// **'Kilograms'**
  String get unitsMetric;

  /// No description provided for @unitsImperial.
  ///
  /// In en, this message translates to:
  /// **'Pounds'**
  String get unitsImperial;

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @weightTotal.
  ///
  /// In en, this message translates to:
  /// **'= {weight} total'**
  String weightTotal(String weight);

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @noCategory.
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get noCategory;

  /// No description provided for @createCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get createCategory;

  /// No description provided for @condition.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get condition;

  /// No description provided for @targetWeightTitle.
  ///
  /// In en, this message translates to:
  /// **'Target pack weight'**
  String get targetWeightTitle;

  /// No description provided for @weightIn.
  ///
  /// In en, this message translates to:
  /// **'Weight ({unit})'**
  String weightIn(String unit);

  /// No description provided for @clearTargetHint.
  ///
  /// In en, this message translates to:
  /// **'0 or empty removes the target'**
  String get clearTargetHint;

  /// No description provided for @emptyPackTitle.
  ///
  /// In en, this message translates to:
  /// **'Your pack is empty'**
  String get emptyPackTitle;

  /// No description provided for @emptyPackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tick gear in Inventory to add it to your pack and see its weight.'**
  String get emptyPackSubtitle;

  /// No description provided for @goToInventory.
  ///
  /// In en, this message translates to:
  /// **'Go to Inventory'**
  String get goToInventory;

  /// No description provided for @setTarget.
  ///
  /// In en, this message translates to:
  /// **'Set target weight'**
  String get setTarget;

  /// No description provided for @changeTarget.
  ///
  /// In en, this message translates to:
  /// **'Change target weight'**
  String get changeTarget;

  /// No description provided for @baseWeightHint.
  ///
  /// In en, this message translates to:
  /// **'Excludes food, water, consumables, and worn items'**
  String get baseWeightHint;

  /// No description provided for @itemDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get itemDescription;

  /// No description provided for @fieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get fieldDescription;

  /// No description provided for @addProductLink.
  ///
  /// In en, this message translates to:
  /// **'Add link'**
  String get addProductLink;

  /// No description provided for @addItemByLink.
  ///
  /// In en, this message translates to:
  /// **'Add from a link'**
  String get addItemByLink;

  /// No description provided for @campingStoveProductName.
  ///
  /// In en, this message translates to:
  /// **'Camping stove {model}'**
  String campingStoveProductName(String model);

  /// No description provided for @fillFromProductLink.
  ///
  /// In en, this message translates to:
  /// **'Fill from link'**
  String get fillFromProductLink;

  /// No description provided for @loadingProductPage.
  ///
  /// In en, this message translates to:
  /// **'Reading the page…'**
  String get loadingProductPage;

  /// No description provided for @productPageFilled.
  ///
  /// In en, this message translates to:
  /// **'Check the suggested details before saving'**
  String get productPageFilled;

  /// No description provided for @productPageNoWeight.
  ///
  /// In en, this message translates to:
  /// **'Enter the weight manually'**
  String get productPageNoWeight;

  /// No description provided for @productPageFieldsKept.
  ///
  /// In en, this message translates to:
  /// **'Your current entries were kept'**
  String get productPageFieldsKept;

  /// No description provided for @productPageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not read the details. You can fill in the item manually'**
  String get productPageUnavailable;

  /// No description provided for @productPageAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'This site limits autofill. Open the product page and enter the details manually'**
  String get productPageAccessDenied;

  /// No description provided for @productLink.
  ///
  /// In en, this message translates to:
  /// **'Product link'**
  String get productLink;

  /// No description provided for @openProductLink.
  ///
  /// In en, this message translates to:
  /// **'Open product page'**
  String get openProductLink;

  /// No description provided for @invalidProductLink.
  ///
  /// In en, this message translates to:
  /// **'Enter a web address starting with https:// or http://'**
  String get invalidProductLink;

  /// No description provided for @productLinkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get productLinkOpenFailed;

  /// No description provided for @consumableHint.
  ///
  /// In en, this message translates to:
  /// **'Counts toward total pack weight and is excluded from base weight'**
  String get consumableHint;

  /// No description provided for @weightRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Pack weight'**
  String get weightRoleLabel;

  /// No description provided for @inBackpack.
  ///
  /// In en, this message translates to:
  /// **'In backpack'**
  String get inBackpack;

  /// No description provided for @wornOnYou.
  ///
  /// In en, this message translates to:
  /// **'Worn: {weight}'**
  String wornOnYou(String weight);

  /// No description provided for @wornLabel.
  ///
  /// In en, this message translates to:
  /// **'Worn'**
  String get wornLabel;

  /// No description provided for @wornHint.
  ///
  /// In en, this message translates to:
  /// **'Boots, the jacket you hike in — not counted in the pack weight'**
  String get wornHint;

  /// No description provided for @wornTag.
  ///
  /// In en, this message translates to:
  /// **'worn'**
  String get wornTag;

  /// No description provided for @wornBadge.
  ///
  /// In en, this message translates to:
  /// **'On body'**
  String get wornBadge;

  /// No description provided for @wornColumn.
  ///
  /// In en, this message translates to:
  /// **'Worn'**
  String get wornColumn;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @removeFromTrip.
  ///
  /// In en, this message translates to:
  /// **'Remove from trip'**
  String get removeFromTrip;

  /// No description provided for @totalWeight.
  ///
  /// In en, this message translates to:
  /// **'In pack'**
  String get totalWeight;

  /// No description provided for @baseWeight.
  ///
  /// In en, this message translates to:
  /// **'Base'**
  String get baseWeight;

  /// No description provided for @emptyBaseWeight.
  ///
  /// In en, this message translates to:
  /// **'Base weight is empty — everything is food, water, consumable, or worn.'**
  String get emptyBaseWeight;

  /// No description provided for @shareTripList.
  ///
  /// In en, this message translates to:
  /// **'Share trip list'**
  String get shareTripList;

  /// No description provided for @shareTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Share list'**
  String get shareTripTitle;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'List copied'**
  String get copied;

  /// No description provided for @inPackSummary.
  ///
  /// In en, this message translates to:
  /// **'Pack: {weight}'**
  String inPackSummary(String weight);

  /// No description provided for @baseSummary.
  ///
  /// In en, this message translates to:
  /// **'Base: {weight}'**
  String baseSummary(String weight);

  /// No description provided for @wornSummary.
  ///
  /// In en, this message translates to:
  /// **'Worn: {weight}'**
  String wornSummary(String weight);

  /// No description provided for @consumableTag.
  ///
  /// In en, this message translates to:
  /// **'consumable'**
  String get consumableTag;

  /// No description provided for @packingChecklist.
  ///
  /// In en, this message translates to:
  /// **'Packing checklist'**
  String get packingChecklist;

  /// No description provided for @packDone.
  ///
  /// In en, this message translates to:
  /// **'All packed'**
  String get packDone;

  /// No description provided for @packingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tick off what\'s already in your pack'**
  String get packingSubtitle;

  /// No description provided for @emptyInventory.
  ///
  /// In en, this message translates to:
  /// **'Your inventory is empty'**
  String get emptyInventory;

  /// No description provided for @addFirstItem.
  ///
  /// In en, this message translates to:
  /// **'Add your first item'**
  String get addFirstItem;

  /// No description provided for @myInventory.
  ///
  /// In en, this message translates to:
  /// **'My inventory'**
  String get myInventory;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Find an item…'**
  String get searchHint;

  /// No description provided for @nothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get nothingFound;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @resetAll.
  ///
  /// In en, this message translates to:
  /// **'Reset all'**
  String get resetAll;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @lightestFirst.
  ///
  /// In en, this message translates to:
  /// **'Lightest first'**
  String get lightestFirst;

  /// No description provided for @heaviestFirst.
  ///
  /// In en, this message translates to:
  /// **'Heaviest first'**
  String get heaviestFirst;

  /// No description provided for @defaultOrder.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultOrder;

  /// No description provided for @showItems.
  ///
  /// In en, this message translates to:
  /// **'Show ({items})'**
  String showItems(String items);

  /// No description provided for @packingFor.
  ///
  /// In en, this message translates to:
  /// **'Packing for: '**
  String get packingFor;

  /// No description provided for @startOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get startOver;

  /// No description provided for @packingHint.
  ///
  /// In en, this message translates to:
  /// **'Tick off what\'s already in your pack. The list itself is put together with the checkboxes in Inventory.'**
  String get packingHint;

  /// No description provided for @allPacked.
  ///
  /// In en, this message translates to:
  /// **'All packed — ready to go'**
  String get allPacked;

  /// No description provided for @packedProgress.
  ///
  /// In en, this message translates to:
  /// **'{packed} of {total} packed'**
  String packedProgress(int packed, int total);

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @tripCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 trip} other{{count} trips}}'**
  String tripCount(int count);

  /// No description provided for @allYourGear.
  ///
  /// In en, this message translates to:
  /// **'All your gear'**
  String get allYourGear;

  /// No description provided for @attentionRepair.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item needs repair} other{{count} items need repair}}'**
  String attentionRepair(int count);

  /// No description provided for @attentionReplace.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item to replace} other{{count} items to replace}}'**
  String attentionReplace(int count);

  /// No description provided for @sectionData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get sectionData;

  /// No description provided for @importFromFile.
  ///
  /// In en, this message translates to:
  /// **'Import from file'**
  String get importFromFile;

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get exportExcel;

  /// No description provided for @exportLighterPack.
  ///
  /// In en, this message translates to:
  /// **'Export for LighterPack (CSV)'**
  String get exportLighterPack;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import into inventory'**
  String get importTitle;

  /// No description provided for @importMappingTitle.
  ///
  /// In en, this message translates to:
  /// **'File columns'**
  String get importMappingTitle;

  /// No description provided for @importPreviewAction.
  ///
  /// In en, this message translates to:
  /// **'Preview import'**
  String get importPreviewAction;

  /// No description provided for @importOptionalColumns.
  ///
  /// In en, this message translates to:
  /// **'Optional fields'**
  String get importOptionalColumns;

  /// No description provided for @importWeightEach.
  ///
  /// In en, this message translates to:
  /// **'Weight per item'**
  String get importWeightEach;

  /// No description provided for @importColumnSample.
  ///
  /// In en, this message translates to:
  /// **'From the file: {values}'**
  String importColumnSample(String values);

  /// No description provided for @importColumnEmpty.
  ///
  /// In en, this message translates to:
  /// **'This column is empty'**
  String get importColumnEmpty;

  /// No description provided for @importCreateCategory.
  ///
  /// In en, this message translates to:
  /// **'Create new category'**
  String get importCreateCategory;

  /// No description provided for @importExistingCategory.
  ///
  /// In en, this message translates to:
  /// **'Existing: {name}'**
  String importExistingCategory(String name);

  /// No description provided for @importSuggestCategories.
  ///
  /// In en, this message translates to:
  /// **'Suggest categories'**
  String get importSuggestCategories;

  /// No description provided for @importWithoutCategory.
  ///
  /// In en, this message translates to:
  /// **'No category in the file'**
  String get importWithoutCategory;

  /// No description provided for @importItemCategory.
  ///
  /// In en, this message translates to:
  /// **'Category for “{name}”'**
  String importItemCategory(String name);

  /// No description provided for @importDescriptionColumn.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get importDescriptionColumn;

  /// No description provided for @importLinkColumn.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get importLinkColumn;

  /// No description provided for @importPriceColumn.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get importPriceColumn;

  /// No description provided for @importColumnUnit.
  ///
  /// In en, this message translates to:
  /// **'From column: {column}'**
  String importColumnUnit(String column);

  /// No description provided for @importItemWeight.
  ///
  /// In en, this message translates to:
  /// **'{quantity} × {weight}'**
  String importItemWeight(int quantity, String weight);

  /// No description provided for @fieldUnit.
  ///
  /// In en, this message translates to:
  /// **'Weight unit'**
  String get fieldUnit;

  /// No description provided for @fieldConsumable.
  ///
  /// In en, this message translates to:
  /// **'Consumable'**
  String get fieldConsumable;

  /// No description provided for @defaultUnit.
  ///
  /// In en, this message translates to:
  /// **'When no unit is given'**
  String get defaultUnit;

  /// No description provided for @columnNone.
  ///
  /// In en, this message translates to:
  /// **'— none —'**
  String get columnNone;

  /// No description provided for @columnN.
  ///
  /// In en, this message translates to:
  /// **'Column {n}'**
  String columnN(int n);

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @newCategoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new category} other{{count} new categories}}'**
  String newCategoryCount(int count);

  /// No description provided for @skippedRows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row skipped} other{{count} rows skipped}}'**
  String skippedRows(int count);

  /// No description provided for @importSourceRow.
  ///
  /// In en, this message translates to:
  /// **'Row {number}'**
  String importSourceRow(int number);

  /// No description provided for @importUnnamedItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item without a name} other{{count} items without a name}}'**
  String importUnnamedItems(int count);

  /// No description provided for @importUnnamedItem.
  ///
  /// In en, this message translates to:
  /// **'No name'**
  String get importUnnamedItem;

  /// No description provided for @importMissingWeight.
  ///
  /// In en, this message translates to:
  /// **'Missing weight'**
  String get importMissingWeight;

  /// No description provided for @importInvalidWeight.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read weight “{value}”'**
  String importInvalidWeight(String value);

  /// No description provided for @duplicatesFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item is already in your inventory} other{{count} items are already in your inventory}}'**
  String duplicatesFound(int count);

  /// No description provided for @duplicatesSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip them'**
  String get duplicatesSkip;

  /// No description provided for @duplicatesAdd.
  ///
  /// In en, this message translates to:
  /// **'Add copies'**
  String get duplicatesAdd;

  /// No description provided for @alreadyHave.
  ///
  /// In en, this message translates to:
  /// **'already there'**
  String get alreadyHave;

  /// No description provided for @importButton.
  ///
  /// In en, this message translates to:
  /// **'Import {items}'**
  String importButton(String items);

  /// No description provided for @nothingToImport.
  ///
  /// In en, this message translates to:
  /// **'Nothing to import'**
  String get nothingToImport;

  /// No description provided for @adjustColumns.
  ///
  /// In en, this message translates to:
  /// **'Adjust columns'**
  String get adjustColumns;

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'Added: {items}'**
  String importDone(String items);

  /// No description provided for @importReadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the file. Use .csv or .xlsx — an old .xls can be saved as .xlsx in Excel.'**
  String get importReadError;

  /// No description provided for @importSaveError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the items. Try again.'**
  String get importSaveError;

  /// No description provided for @saveToPhone.
  ///
  /// In en, this message translates to:
  /// **'Save to phone'**
  String get saveToPhone;

  /// No description provided for @sendTo.
  ///
  /// In en, this message translates to:
  /// **'Send…'**
  String get sendTo;

  /// No description provided for @fileSaved.
  ///
  /// In en, this message translates to:
  /// **'File saved'**
  String get fileSaved;

  /// No description provided for @colWeightEach.
  ///
  /// In en, this message translates to:
  /// **'Weight each, {unit}'**
  String colWeightEach(String unit);

  /// No description provided for @colWeightTotal.
  ///
  /// In en, this message translates to:
  /// **'Total weight, {unit}'**
  String colWeightTotal(String unit);

  /// No description provided for @sectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get sectionSettings;

  /// No description provided for @sectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sectionAbout;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @watchIntro.
  ///
  /// In en, this message translates to:
  /// **'Watch intro'**
  String get watchIntro;

  /// No description provided for @introPrompt.
  ///
  /// In en, this message translates to:
  /// **'Time for the trail?'**
  String get introPrompt;

  /// No description provided for @introAction.
  ///
  /// In en, this message translates to:
  /// **'Hit the trail'**
  String get introAction;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// No description provided for @clearAllData.
  ///
  /// In en, this message translates to:
  /// **'Delete all data'**
  String get clearAllData;

  /// No description provided for @clearAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all data?'**
  String get clearAllTitle;

  /// No description provided for @clearAllBody.
  ///
  /// In en, this message translates to:
  /// **'All items, categories and trips will be deleted for good. Your settings stay.'**
  String get clearAllBody;

  /// No description provided for @clearAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get clearAllConfirm;

  /// No description provided for @tripDates.
  ///
  /// In en, this message translates to:
  /// **'Trip dates'**
  String get tripDates;

  /// No description provided for @editTrip.
  ///
  /// In en, this message translates to:
  /// **'Edit trip'**
  String get editTrip;

  /// No description provided for @newTrip.
  ///
  /// In en, this message translates to:
  /// **'New trip'**
  String get newTrip;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @tripNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Weekend in the mountains'**
  String get tripNameHint;

  /// No description provided for @datesOptional.
  ///
  /// In en, this message translates to:
  /// **'Dates (optional)'**
  String get datesOptional;

  /// No description provided for @pickDates.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get pickDates;

  /// No description provided for @clearDates.
  ///
  /// In en, this message translates to:
  /// **'Clear dates'**
  String get clearDates;

  /// No description provided for @targetOptional.
  ///
  /// In en, this message translates to:
  /// **'Target pack weight, {unit} (optional)'**
  String targetOptional(String unit);

  /// No description provided for @startFrom.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get startFrom;

  /// No description provided for @emptyList.
  ///
  /// In en, this message translates to:
  /// **'Empty list'**
  String get emptyList;

  /// No description provided for @listOfTrip.
  ///
  /// In en, this message translates to:
  /// **'List from “{name}”'**
  String listOfTrip(String name);

  /// No description provided for @createTrip.
  ///
  /// In en, this message translates to:
  /// **'Create trip'**
  String get createTrip;

  /// No description provided for @noTrips.
  ///
  /// In en, this message translates to:
  /// **'No trips yet'**
  String get noTrips;

  /// No description provided for @noTripsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a trip to put together its gear list and keep an eye on the weight.'**
  String get noTripsSubtitle;

  /// No description provided for @myTrips.
  ///
  /// In en, this message translates to:
  /// **'My trips'**
  String get myTrips;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive · {n}'**
  String archive(int n);

  /// No description provided for @turnIntoTrip.
  ///
  /// In en, this message translates to:
  /// **'Turn into a trip'**
  String get turnIntoTrip;

  /// No description provided for @deleteTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String deleteTripTitle(String name);

  /// No description provided for @deleteTripBody.
  ///
  /// In en, this message translates to:
  /// **'This trip\'s list will be deleted. The items themselves stay in Inventory.'**
  String get deleteTripBody;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @allTrips.
  ///
  /// In en, this message translates to:
  /// **'All trips'**
  String get allTrips;

  /// No description provided for @signInOrCreate.
  ///
  /// In en, this message translates to:
  /// **'Sign in or create an account'**
  String get signInOrCreate;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out. Your gear and trips are still on this phone.'**
  String get signedOut;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'The account and everything stored in the cloud will be deleted for good. Gear and trips on this phone stay.'**
  String get deleteAccountBody;

  /// No description provided for @passwordToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Password to confirm'**
  String get passwordToConfirm;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAccountConfirm;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get accountDeleted;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get registerTitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordRule.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get passwordRule;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// No description provided for @registerButton.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get registerButton;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccountYet.
  ///
  /// In en, this message translates to:
  /// **'No account yet?'**
  String get noAccountYet;

  /// No description provided for @registerLink.
  ///
  /// In en, this message translates to:
  /// **'Create one'**
  String get registerLink;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get haveAccount;

  /// No description provided for @signInLink.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInLink;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String signedInAs(Object email);

  /// No description provided for @resetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetTitle;

  /// No description provided for @resetIntro.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email you a 6-digit code to set a new password with.'**
  String get resetIntro;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a code to {email}. Not there? Check your spam folder.'**
  String codeSentTo(Object email);

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code from the email'**
  String get code;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @saveAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Save and sign in'**
  String get saveAndSignIn;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Send the code again'**
  String get resendCode;

  /// No description provided for @resendIn.
  ///
  /// In en, this message translates to:
  /// **'Send again in {seconds}s'**
  String resendIn(Object seconds);

  /// No description provided for @pleaseWait.
  ///
  /// In en, this message translates to:
  /// **'One moment…'**
  String get pleaseWait;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password'**
  String get errorInvalidCredentials;

  /// No description provided for @errorEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists — try signing in'**
  String get errorEmailTaken;

  /// No description provided for @errorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Check the email address'**
  String get errorInvalidEmail;

  /// No description provided for @errorPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'The password needs at least 8 characters'**
  String get errorPasswordTooShort;

  /// No description provided for @errorInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'The code is wrong or has expired — request a new one'**
  String get errorInvalidCode;

  /// No description provided for @errorWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password'**
  String get errorWrongPassword;

  /// No description provided for @errorTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in a minute'**
  String get errorTooManyAttempts;

  /// No description provided for @errorNoConnection.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check your connection'**
  String get errorNoConnection;

  /// No description provided for @errorMailUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t send email right now. Try again later'**
  String get errorMailUnavailable;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again'**
  String get errorGeneric;

  /// No description provided for @errorEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get errorEnterPassword;

  /// No description provided for @errorCodeDigits.
  ///
  /// In en, this message translates to:
  /// **'The code has 6 digits'**
  String get errorCodeDigits;

  /// No description provided for @confirmEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email'**
  String get confirmEmailTitle;

  /// No description provided for @confirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmButton;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'What should we call you'**
  String get displayName;

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameHint;

  /// No description provided for @nameOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional. You can leave it empty.'**
  String get nameOptional;

  /// No description provided for @addName.
  ///
  /// In en, this message translates to:
  /// **'Add your name'**
  String get addName;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncing;

  /// No description provided for @syncedAt.
  ///
  /// In en, this message translates to:
  /// **'Synced at {time}'**
  String syncedAt(String time);

  /// No description provided for @syncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline — will sync later'**
  String get syncOffline;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t sync — will try again later'**
  String get syncFailed;

  /// No description provided for @howManyToTake.
  ///
  /// In en, this message translates to:
  /// **'How many to take?'**
  String get howManyToTake;

  /// No description provided for @takeAll.
  ///
  /// In en, this message translates to:
  /// **'Take all ({n})'**
  String takeAll(int n);

  /// No description provided for @saveChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Save changes?'**
  String get saveChangesTitle;

  /// No description provided for @dontSave.
  ///
  /// In en, this message translates to:
  /// **'Don’t save'**
  String get dontSave;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreActions;

  /// No description provided for @draftNameNote.
  ///
  /// In en, this message translates to:
  /// **'Give the draft a name to turn it into a trip.'**
  String get draftNameNote;

  /// No description provided for @tripNameExists.
  ///
  /// In en, this message translates to:
  /// **'You already have a trip with this name'**
  String get tripNameExists;

  /// No description provided for @selectTrip.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get selectTrip;

  /// No description provided for @deleteItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String deleteItemTitle(String name);

  /// No description provided for @cantBeUndone.
  ///
  /// In en, this message translates to:
  /// **'This can’t be undone.'**
  String get cantBeUndone;

  /// No description provided for @dontAskAgain.
  ///
  /// In en, this message translates to:
  /// **'Don’t ask again'**
  String get dontAskAgain;

  /// No description provided for @deleteCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String deleteCategoryTitle(String name);

  /// No description provided for @deleteCategoryBody.
  ///
  /// In en, this message translates to:
  /// **'Items move to Unsorted.'**
  String get deleteCategoryBody;

  /// No description provided for @deleteCategoryItemCount.
  ///
  /// In en, this message translates to:
  /// **'{items} in this category.'**
  String deleteCategoryItemCount(String items);

  /// No description provided for @deleteCategoryOnly.
  ///
  /// In en, this message translates to:
  /// **'Category only'**
  String get deleteCategoryOnly;

  /// No description provided for @deleteCategoryAndItems.
  ///
  /// In en, this message translates to:
  /// **'Category and items'**
  String get deleteCategoryAndItems;

  /// No description provided for @deleteCategoryAndItemsBody.
  ///
  /// In en, this message translates to:
  /// **'Items are removed from your inventory and all trips.'**
  String get deleteCategoryAndItemsBody;

  /// No description provided for @deleteCategoryAction.
  ///
  /// In en, this message translates to:
  /// **'Delete category'**
  String get deleteCategoryAction;

  /// No description provided for @deleteCategoryWithItemsAction.
  ///
  /// In en, this message translates to:
  /// **'Delete with items'**
  String get deleteCategoryWithItemsAction;

  /// No description provided for @askBeforeDeletingItems.
  ///
  /// In en, this message translates to:
  /// **'Ask before deleting an item'**
  String get askBeforeDeletingItems;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'Selected: {count}'**
  String selectedCount(int count);

  /// No description provided for @addToTrip.
  ///
  /// In en, this message translates to:
  /// **'To trip'**
  String get addToTrip;

  /// No description provided for @move.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get move;

  /// No description provided for @moveToCategory.
  ///
  /// In en, this message translates to:
  /// **'Move to category'**
  String get moveToCategory;

  /// No description provided for @deleteItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {items}?'**
  String deleteItemsTitle(String items);

  /// No description provided for @startSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your inventory'**
  String get startSetupTitle;

  /// No description provided for @startSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick the categories you want — you can always rename or remove them.'**
  String get startSetupSubtitle;

  /// No description provided for @startSetupRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended categories'**
  String get startSetupRecommended;

  /// No description provided for @startSetupSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get startSetupSelectAll;

  /// No description provided for @startSetupClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get startSetupClearAll;

  /// No description provided for @startSetupCreateCategories.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Create {count} category} other{Create {count} categories}}'**
  String startSetupCreateCategories(int count);

  /// No description provided for @startSetupStartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start with an empty list'**
  String get startSetupStartEmpty;

  /// No description provided for @startSetupImport.
  ///
  /// In en, this message translates to:
  /// **'Import from file (LighterPack / Excel)'**
  String get startSetupImport;

  /// No description provided for @startSetupUnitsMetric.
  ///
  /// In en, this message translates to:
  /// **'g, kg'**
  String get startSetupUnitsMetric;

  /// No description provided for @startSetupUnitsImperial.
  ///
  /// In en, this message translates to:
  /// **'oz, lb'**
  String get startSetupUnitsImperial;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
