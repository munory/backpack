// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get navHome => 'Главная';

  @override
  String get navInventory => 'Инвентарь';

  @override
  String get navTrips => 'Походы';

  @override
  String get navProfile => 'Профиль';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get create => 'Создать';

  @override
  String get delete => 'Удалить';

  @override
  String get edit => 'Редактировать';

  @override
  String get duplicate => 'Дублировать';

  @override
  String get gotIt => 'Понятно';

  @override
  String get all => 'Все';

  @override
  String nOfM(int n, int m) {
    return '$n из $m';
  }

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вещей',
      few: '$count вещи',
      one: '$count вещь',
    );
    return '$_temp0';
  }

  @override
  String categoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count категорий',
      few: '$count категории',
      one: '$count категория',
    );
    return '$_temp0';
  }

  @override
  String quantitySuffix(int n) {
    return '($n шт.)';
  }

  @override
  String get copyWord => 'копия';

  @override
  String get conditionReady => 'Готово к походу';

  @override
  String get conditionNeedsRepair => 'Требует ремонта';

  @override
  String get conditionReplace => 'Под замену';

  @override
  String get packFood => 'Еда';

  @override
  String get packGear => 'Снаряжение';

  @override
  String get packWater => 'Вода';

  @override
  String get seedPacks => 'Рюкзаки';

  @override
  String get seedSleep => 'Спальная система';

  @override
  String get seedKitchen => 'Кухня';

  @override
  String get seedClothing => 'Одежда';

  @override
  String get uncategorized => 'Неразобранное';

  @override
  String get draft => 'Черновик';

  @override
  String get categoryHasChildren =>
      'Сначала удали или перенеси дочерние категории — у этой категории ещё есть вложенные.';

  @override
  String get categoryEmpty => 'Пока пусто';

  @override
  String get addItem => 'Добавить вещь';

  @override
  String takeN(int n) {
    return 'Беру $n';
  }

  @override
  String get categoryNameRequired => 'Введи название категории';

  @override
  String categoryNameTaken(String name) {
    return 'Категория «$name» уже есть';
  }

  @override
  String subcategoryNameTaken(String name, String parent) {
    return 'В «$parent» уже есть подкатегория «$name»';
  }

  @override
  String get noCategoriesYetInfo =>
      'Пока нет ни одной категории — создайте первую, и потом сможете сделать её родителем для новых.';

  @override
  String get newCategory => 'Новая категория';

  @override
  String get editCategory => 'Редактировать категорию';

  @override
  String get categoryName => 'Название категории';

  @override
  String get parentCategory => 'Родительская категория';

  @override
  String get noParent => 'Нет (основная категория)';

  @override
  String get section => 'Раздел';

  @override
  String get icon => 'Иконка';

  @override
  String get color => 'Цвет';

  @override
  String get itemNameRequired => 'Введи название вещи';

  @override
  String itemNameExistsIn(String category) {
    return 'Уже есть в категории «$category»';
  }

  @override
  String get itemNameExists => 'Такая вещь уже есть';

  @override
  String get weightRequired => 'Укажи вес';

  @override
  String get editItem => 'Редактировать вещь';

  @override
  String get itemName => 'Название вещи';

  @override
  String get weight => 'Вес';

  @override
  String get unitG => 'г';

  @override
  String get unitOz => 'унц.';

  @override
  String get unitKg => 'кг';

  @override
  String get unitLb => 'фнт';

  @override
  String get weightUnits => 'Единицы веса';

  @override
  String get unitsMetric => 'Килограммы';

  @override
  String get unitsImperial => 'Фунты';

  @override
  String get quantity => 'Количество';

  @override
  String weightTotal(String weight) {
    return '= $weight всего';
  }

  @override
  String get category => 'Категория';

  @override
  String get noCategory => 'Без категории';

  @override
  String get createCategory => 'Создать категорию';

  @override
  String get condition => 'Состояние';

  @override
  String get targetWeightTitle => 'Целевой вес рюкзака';

  @override
  String weightIn(String unit) {
    return 'Вес ($unit)';
  }

  @override
  String get clearTargetHint => '0 или пусто — убрать цель';

  @override
  String get emptyPackTitle => 'Твой рюкзак пуст';

  @override
  String get emptyPackSubtitle =>
      'Отметь снаряжение как \"в рюкзаке\" в Инвентаре, чтобы увидеть вес.';

  @override
  String get goToInventory => 'Перейти в Инвентарь';

  @override
  String get setTarget => 'Задать целевой вес';

  @override
  String get changeTarget => 'Изменить целевой вес';

  @override
  String get baseWeightHint => 'Без еды, воды, расходников и того, что надето';

  @override
  String get itemDescription => 'Описание (необязательно)';

  @override
  String get fieldDescription => 'Описание';

  @override
  String get addProductLink => 'Добавить ссылку';

  @override
  String get addItemByLink => 'Добавить по ссылке';

  @override
  String campingStoveProductName(String model) {
    return 'Горелка $model';
  }

  @override
  String get fillFromProductLink => 'Заполнить по ссылке';

  @override
  String get loadingProductPage => 'Читаем страницу…';

  @override
  String get productPageFilled =>
      'Проверьте предложенные данные перед сохранением';

  @override
  String get productPageNoWeight => 'Вес нужно указать вручную';

  @override
  String get productPageFieldsKept => 'Введённые данные сохранены';

  @override
  String get productPageUnavailable =>
      'Не удалось получить данные. Вещь можно заполнить вручную';

  @override
  String get productPageAccessDenied =>
      'Сайт ограничивает автозаполнение. Откройте страницу товара и заполните данные вручную';

  @override
  String get productLink => 'Ссылка на товар';

  @override
  String get openProductLink => 'Открыть страницу товара';

  @override
  String get invalidProductLink =>
      'Вставьте адрес страницы, который начинается с https:// или http://';

  @override
  String get productLinkOpenFailed => 'Не удалось открыть ссылку';

  @override
  String get consumableHint => 'Входит в вес рюкзака, исключается из базового';

  @override
  String get weightRoleLabel => 'В расчёте веса';

  @override
  String get inBackpack => 'В рюкзаке';

  @override
  String wornOnYou(String weight) {
    return 'На себе: $weight';
  }

  @override
  String get wornLabel => 'Надето на мне';

  @override
  String get wornHint =>
      'Обувь, куртка, в которой идёшь, — не входит в вес рюкзака';

  @override
  String get wornTag => 'надето';

  @override
  String get wornBadge => 'На себе';

  @override
  String get wornColumn => 'Надето';

  @override
  String get yes => 'Да';

  @override
  String get removeFromTrip => 'Убрать из похода';

  @override
  String get totalWeight => 'В рюкзаке';

  @override
  String get baseWeight => 'Базовый';

  @override
  String get emptyBaseWeight =>
      'В базовом весе пока пусто — все вещи относятся к еде, воде, расходникам или надеты.';

  @override
  String get shareTripList => 'Поделиться списком похода';

  @override
  String get shareTripTitle => 'Поделиться списком';

  @override
  String get copy => 'Скопировать';

  @override
  String get copied => 'Список скопирован';

  @override
  String inPackSummary(String weight) {
    return 'В рюкзаке: $weight';
  }

  @override
  String baseSummary(String weight) {
    return 'Базовый: $weight';
  }

  @override
  String wornSummary(String weight) {
    return 'На себе: $weight';
  }

  @override
  String get consumableTag => 'расходник';

  @override
  String get packingChecklist => 'Чек-лист сборов';

  @override
  String get packDone => 'Рюкзак собран';

  @override
  String get packingSubtitle => 'Отмечай, что уже лежит в рюкзаке';

  @override
  String get emptyInventory => 'Твой инвентарь пуст';

  @override
  String get addFirstItem => 'Добавить первую вещь';

  @override
  String get myInventory => 'Мой инвентарь';

  @override
  String get searchHint => 'Найти вещь…';

  @override
  String get nothingFound => 'Ничего не нашлось';

  @override
  String get filters => 'Фильтры';

  @override
  String get resetAll => 'Сбросить всё';

  @override
  String get sort => 'Сортировка';

  @override
  String get lightestFirst => 'Сначала лёгкие';

  @override
  String get heaviestFirst => 'Сначала тяжёлые';

  @override
  String get defaultOrder => 'По умолчанию';

  @override
  String showItems(String items) {
    return 'Показать ($items)';
  }

  @override
  String get packingFor => 'Собираю для: ';

  @override
  String get startOver => 'Начать заново';

  @override
  String get packingHint =>
      'Отмечай, что уже лежит в рюкзаке. Сам список вещей собирается галочками в Инвентаре.';

  @override
  String get allPacked => 'Всё уложено, можно в путь';

  @override
  String packedProgress(int packed, int total) {
    return '$packed из $total уложено';
  }

  @override
  String get profile => 'Профиль';

  @override
  String get appearance => 'Внешний вид';

  @override
  String get themeSystem => 'Системная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get language => 'Язык';

  @override
  String get languageSystem => 'Системный';

  @override
  String tripCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count походов',
      few: '$count похода',
      one: '$count поход',
    );
    return '$_temp0';
  }

  @override
  String get allYourGear => 'Весь инвентарь';

  @override
  String attentionRepair(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вещей требуют ремонта',
      few: '$count вещи требуют ремонта',
      one: '$count вещь требует ремонта',
    );
    return '$_temp0';
  }

  @override
  String attentionReplace(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вещей под замену',
      few: '$count вещи под замену',
      one: '$count вещь под замену',
    );
    return '$_temp0';
  }

  @override
  String get sectionData => 'Данные';

  @override
  String get importFromFile => 'Импорт из файла';

  @override
  String get exportExcel => 'Экспорт в Excel';

  @override
  String get exportLighterPack => 'Экспорт для LighterPack (CSV)';

  @override
  String get importTitle => 'Импорт в Инвентарь';

  @override
  String get importMappingTitle => 'Колонки файла';

  @override
  String get importPreviewAction => 'К предпросмотру';

  @override
  String get importOptionalColumns => 'Дополнительные поля';

  @override
  String get importWeightEach => 'Вес за штуку';

  @override
  String importColumnSample(String values) {
    return 'Из файла: $values';
  }

  @override
  String get importColumnEmpty => 'В этом столбце нет данных';

  @override
  String get importCreateCategory => 'Создать новую категорию';

  @override
  String importExistingCategory(String name) {
    return 'В существующую: $name';
  }

  @override
  String get importSuggestCategories => 'Подобрать категории';

  @override
  String get importWithoutCategory => 'Без категории в файле';

  @override
  String importItemCategory(String name) {
    return 'Категория для «$name»';
  }

  @override
  String get importDescriptionColumn => 'Описание';

  @override
  String get importLinkColumn => 'Ссылка';

  @override
  String get importPriceColumn => 'Цена';

  @override
  String importColumnUnit(String column) {
    return 'Из столбца: $column';
  }

  @override
  String importItemWeight(int quantity, String weight) {
    return '$quantity × $weight';
  }

  @override
  String get fieldUnit => 'Единица веса';

  @override
  String get fieldConsumable => 'Расходник';

  @override
  String get defaultUnit => 'Если единица не указана';

  @override
  String get columnNone => '— нет —';

  @override
  String columnN(int n) {
    return 'Колонка $n';
  }

  @override
  String get next => 'Дальше';

  @override
  String newCategoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых категорий',
      few: '$count новые категории',
      one: '$count новая категория',
    );
    return '$_temp0';
  }

  @override
  String skippedRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count строк пропущено',
      few: '$count строки пропущены',
      one: '$count строка пропущена',
    );
    return '$_temp0';
  }

  @override
  String importSourceRow(int number) {
    return 'Строка $number';
  }

  @override
  String importUnnamedItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вещей без названия',
      few: '$count вещи без названия',
      one: '$count вещь без названия',
    );
    return '$_temp0';
  }

  @override
  String get importUnnamedItem => 'Без названия';

  @override
  String get importMissingWeight => 'Вес не указан';

  @override
  String importInvalidWeight(String value) {
    return 'Вес «$value» не распознан';
  }

  @override
  String duplicatesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вещей уже есть в инвентаре',
      few: '$count вещи уже есть в инвентаре',
      one: '$count вещь уже есть в инвентаре',
    );
    return '$_temp0';
  }

  @override
  String get duplicatesSkip => 'Пропустить их';

  @override
  String get duplicatesAdd => 'Добавить копии';

  @override
  String get alreadyHave => 'уже есть';

  @override
  String importButton(String items) {
    return 'Импортировать $items';
  }

  @override
  String get nothingToImport => 'Нечего импортировать';

  @override
  String get adjustColumns => 'Настроить колонки';

  @override
  String importDone(String items) {
    return 'Добавлено: $items';
  }

  @override
  String get importReadError =>
      'Не получилось прочитать файл. Подойдут .csv и .xlsx — старый .xls можно пересохранить в Excel как .xlsx.';

  @override
  String get importSaveError =>
      'Не получилось добавить вещи. Попробуй ещё раз.';

  @override
  String get saveToPhone => 'Сохранить на телефон';

  @override
  String get sendTo => 'Отправить…';

  @override
  String get fileSaved => 'Файл сохранён';

  @override
  String colWeightEach(String unit) {
    return 'Вес за шт., $unit';
  }

  @override
  String colWeightTotal(String unit) {
    return 'Вес всего, $unit';
  }

  @override
  String get sectionSettings => 'Настройки';

  @override
  String get sectionAbout => 'О приложении';

  @override
  String version(String version) {
    return 'Версия $version';
  }

  @override
  String get watchIntro => 'Показать заставку';

  @override
  String get introPrompt => 'Пора в поход?';

  @override
  String get introAction => 'В путь';

  @override
  String get introSkip => 'Пропустить';

  @override
  String get clearAllData => 'Очистить все данные';

  @override
  String get clearAllTitle => 'Удалить все данные?';

  @override
  String get clearAllBody =>
      'Все вещи, категории и походы удалятся безвозвратно. Настройки останутся.';

  @override
  String get clearAllConfirm => 'Удалить всё';

  @override
  String get tripDates => 'Даты похода';

  @override
  String get editTrip => 'Редактировать поход';

  @override
  String get newTrip => 'Новый поход';

  @override
  String get name => 'Название';

  @override
  String get tripNameHint => 'Например, Карелия на выходные';

  @override
  String get datesOptional => 'Даты (необязательно)';

  @override
  String get pickDates => 'Выбрать даты';

  @override
  String get clearDates => 'Убрать даты';

  @override
  String targetOptional(String unit) {
    return 'Целевой вес рюкзака, $unit (необязательно)';
  }

  @override
  String get startFrom => 'Начать с';

  @override
  String get emptyList => 'Пустой список';

  @override
  String listOfTrip(String name) {
    return 'Список похода «$name»';
  }

  @override
  String get createTrip => 'Создать поход';

  @override
  String get noTrips => 'Походов пока нет';

  @override
  String get noTripsSubtitle =>
      'Создай поход, чтобы собрать для него свой список вещей и следить за весом.';

  @override
  String get myTrips => 'Мои походы';

  @override
  String archive(int n) {
    return 'Архив · $n';
  }

  @override
  String get turnIntoTrip => 'Превратить в поход';

  @override
  String deleteTripTitle(String name) {
    return 'Удалить «$name»?';
  }

  @override
  String get deleteTripBody =>
      'Список вещей этого похода удалится. Сами вещи останутся в Инвентаре.';

  @override
  String get active => 'Активный';

  @override
  String get allTrips => 'Все походы';

  @override
  String get signInOrCreate => 'Войти или создать аккаунт';

  @override
  String get signOut => 'Выйти';

  @override
  String get signedOut => 'Выход выполнен. Вещи и походы остались на телефоне.';

  @override
  String get deleteAccount => 'Удалить аккаунт';

  @override
  String get deleteAccountTitle => 'Удалить аккаунт?';

  @override
  String get deleteAccountBody =>
      'Аккаунт и всё, что хранится в облаке, удалятся навсегда. Вещи и походы на этом телефоне останутся.';

  @override
  String get passwordToConfirm => 'Пароль для подтверждения';

  @override
  String get deleteAccountConfirm => 'Удалить';

  @override
  String get accountDeleted => 'Аккаунт удалён';

  @override
  String get signInTitle => 'Вход';

  @override
  String get registerTitle => 'Регистрация';

  @override
  String get email => 'Почта';

  @override
  String get password => 'Пароль';

  @override
  String get passwordRule => 'Минимум 8 символов';

  @override
  String get showPassword => 'Показать пароль';

  @override
  String get hidePassword => 'Скрыть пароль';

  @override
  String get signInButton => 'Войти';

  @override
  String get registerButton => 'Создать аккаунт';

  @override
  String get forgotPassword => 'Не помню пароль';

  @override
  String get noAccountYet => 'Нет аккаунта?';

  @override
  String get registerLink => 'Зарегистрироваться';

  @override
  String get haveAccount => 'Уже есть аккаунт?';

  @override
  String get signInLink => 'Войти';

  @override
  String signedInAs(Object email) {
    return 'Вход выполнен: $email';
  }

  @override
  String get resetTitle => 'Сброс пароля';

  @override
  String get resetIntro =>
      'Пришлём на почту код из 6 цифр — с ним можно задать новый пароль.';

  @override
  String get sendCode => 'Прислать код';

  @override
  String codeSentTo(Object email) {
    return 'Код отправлен на $email. Если письма нет, загляни в «Спам».';
  }

  @override
  String get code => 'Код из письма';

  @override
  String get newPassword => 'Новый пароль';

  @override
  String get saveAndSignIn => 'Сохранить и войти';

  @override
  String get resendCode => 'Отправить код снова';

  @override
  String resendIn(Object seconds) {
    return 'Отправить снова через $seconds с';
  }

  @override
  String get pleaseWait => 'Секунду…';

  @override
  String get errorInvalidCredentials => 'Неверная почта или пароль';

  @override
  String get errorEmailTaken =>
      'Аккаунт с этой почтой уже есть — попробуй войти';

  @override
  String get errorInvalidEmail => 'Проверь адрес почты';

  @override
  String get errorPasswordTooShort => 'В пароле должно быть минимум 8 символов';

  @override
  String get errorInvalidCode => 'Код неверный или устарел — запроси новый';

  @override
  String get errorWrongPassword => 'Неверный пароль';

  @override
  String get errorTooManyAttempts =>
      'Слишком много попыток. Попробуй через минуту';

  @override
  String get errorNoConnection => 'Нет связи с сервером. Проверь интернет';

  @override
  String get errorMailUnavailable =>
      'Сейчас не получается отправить письмо. Попробуй позже';

  @override
  String get errorGeneric => 'Что-то пошло не так. Попробуй ещё раз';

  @override
  String get errorEnterPassword => 'Введи пароль';

  @override
  String get errorCodeDigits => 'В коде 6 цифр';

  @override
  String get confirmEmailTitle => 'Подтверждение почты';

  @override
  String get confirmButton => 'Подтвердить';

  @override
  String get changeEmail => 'Изменить почту';

  @override
  String get displayName => 'Как к тебе обращаться';

  @override
  String get nameHint => 'Имя';

  @override
  String get nameOptional => 'Необязательно. Можно оставить пустым.';

  @override
  String get addName => 'Добавить имя';

  @override
  String get syncing => 'Синхронизация…';

  @override
  String syncedAt(String time) {
    return 'Синхронизировано в $time';
  }

  @override
  String get syncOffline => 'Нет связи — синхронизируем позже';

  @override
  String get syncFailed => 'Не удалось синхронизировать — попробуем позже';

  @override
  String get howManyToTake => 'Сколько взять?';

  @override
  String takeAll(int n) {
    return 'Беру все ($n)';
  }

  @override
  String get saveChangesTitle => 'Сохранить изменения?';

  @override
  String get dontSave => 'Не сохранять';

  @override
  String get moreActions => 'Ещё';

  @override
  String get draftNameNote => 'Дай черновику название — и он станет походом.';

  @override
  String get tripNameExists => 'Поход с таким названием уже есть';

  @override
  String get selectTrip => 'Выбрать';

  @override
  String deleteItemTitle(String name) {
    return 'Удалить «$name»?';
  }

  @override
  String get cantBeUndone => 'Это нельзя отменить.';

  @override
  String get dontAskAgain => 'Больше не спрашивать';

  @override
  String deleteCategoryTitle(String name) {
    return 'Удалить «$name»?';
  }

  @override
  String get deleteCategoryBody => 'Вещи перейдут в «Неразобранное».';

  @override
  String deleteCategoryItemCount(String items) {
    return 'В категории $items.';
  }

  @override
  String get deleteCategoryOnly => 'Только категорию';

  @override
  String get deleteCategoryAndItems => 'Категорию и вещи';

  @override
  String get deleteCategoryAndItemsBody =>
      'Вещи исчезнут из Инвентаря и всех походов.';

  @override
  String get deleteCategoryAction => 'Удалить категорию';

  @override
  String get deleteCategoryWithItemsAction => 'Удалить с вещами';

  @override
  String get askBeforeDeletingItems => 'Спрашивать перед удалением вещи';

  @override
  String get no => 'Нет';

  @override
  String selectedCount(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get addToTrip => 'В поход';

  @override
  String get move => 'Переместить';

  @override
  String get moveToCategory => 'Переместить в категорию';

  @override
  String deleteItemsTitle(String items) {
    return 'Удалить $items?';
  }

  @override
  String get startSetupTitle => 'Настроим инвентарь';

  @override
  String get startSetupSubtitle =>
      'Отметь нужные категории — их всегда можно изменить или удалить.';

  @override
  String get startSetupRecommended => 'Рекомендуемые категории';

  @override
  String get startSetupSelectAll => 'Выбрать все';

  @override
  String get startSetupClearAll => 'Снять все';

  @override
  String startSetupCreateCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Создать $count категории',
      many: 'Создать $count категорий',
      few: 'Создать $count категории',
      one: 'Создать $count категорию',
    );
    return '$_temp0';
  }

  @override
  String get startSetupStartEmpty => 'Начать с пустого списка';

  @override
  String get startSetupImport => 'Импортировать из файла (LighterPack / Excel)';

  @override
  String get startSetupUnitsMetric => 'г, кг';

  @override
  String get startSetupUnitsImperial => 'oz, lb';
}
