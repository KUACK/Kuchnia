import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuchnia/screens/add_product_screen.dart';
import 'package:kuchnia/screens/edit_product_screen.dart';
import 'package:kuchnia/services/open_food_facts_service.dart';
import 'package:kuchnia/theme/kuchnia_theme.dart';
import 'package:kuchnia/widgets/app_nav_bar.dart';
import 'package:kuchnia/widgets/expiration_date_field.dart';
import 'package:kuchnia/widgets/home_dashboard.dart';
import 'package:kuchnia/widgets/product_actions.dart';
import 'package:kuchnia/widgets/product_tile.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('DM Sans')
      ..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/DMSans-Bold.ttf'));
    await fonts.load();
  });

  void size(WidgetTester tester, double width) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 852);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  testWidgets('Spiżarnia: sześć przykładowych pozycji mieści się w 477 dp', (
    tester,
  ) async {
    size(tester, 360);
    const products = [
      ('Serek Almette z ziołami (Hochland)', '1 × 150 g', 2),
      ('Parówki z szynki Naturalnie 100% (Tarczyński)', '1 × 200 g', 15),
      ('Ser Gouda (Biedronka)', '4 × 250 g', 15),
      ('Protein Pudding Czekoladowy (Zott)', '1 × 200 g', 26),
      ('Moutarde extra forte', '1 × 250 g', 52),
      ('Kalifornijskie pistacje prażone (BakaD’Or)', '1 × 250 g', 52),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: kuchniaTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                for (final (name, quantity, days) in products) ...[
                  ProductTile(
                    dense: true,
                    name: name,
                    category: 'Inne',
                    imageUrl: null,
                    quantity: quantity,
                    date: DateTime(2026, 12, 20 + days),
                    days: days,
                    isSoon: days <= 3,
                    onTap: () {},
                  ),
                  const Divider(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    final tiles = find.byType(ProductTile);
    expect(tiles, findsNWidgets(6));
    expect(
      tester.getBottomLeft(tiles.last).dy - tester.getTopLeft(tiles.first).dy,
      lessThanOrEqualTo(477),
    );
    expect(find.text('Za 2 dni'), findsOneWidget);
    expect(find.text('1 × 150 g · 22.12.2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Start: przewijanie produktów nie przesuwa liczników i przycisków',
    (tester) async {
      size(tester, 360);
      var edited = false;

      Future<void> showProducts(int count) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: kuchniaTheme(Brightness.light),
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: HomeDashboard(
                      productCount: count,
                      productBuilder: (_, index) => SizedBox(
                        height: index == 0 ? 145 : 88,
                        child: Center(child: Text('Produkt $index')),
                      ),
                      stats: const SizedBox(
                        height: 60,
                        child: Center(child: Text('w spiżarni')),
                      ),
                      onEdit: () => edited = true,
                    ),
                  ),
                  AddProductBar(onPressed: () {}),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await showProducts(1);
      final edit = find.text('Usuń / Edytuj');
      final stats = find.text('w spiżarni');
      final editY = tester.getCenter(edit).dy;
      final statsY = tester.getCenter(stats).dy;
      expect(
        tester.getTopLeft(find.byType(AddProductBar)).dy - editY,
        inInclusiveRange(20, 32),
      );
      expect(editY - statsY, inInclusiveRange(50, 70));

      await showProducts(3);
      expect(find.byType(SliverList), findsNothing);
      final firstY = tester.getCenter(find.text('Produkt 0')).dy;
      await tester.drag(find.text('Produkt 0'), const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Produkt 0')).dy, firstY);
      expect(tester.getCenter(stats).dy, statsY);

      await showProducts(4);
      expect(find.byType(SliverList), findsOneWidget);
      await showProducts(19);
      expect(tester.getCenter(find.text('Produkt 2')).dy, lessThan(statsY));
      await tester.scrollUntilVisible(find.text('Produkt 18'), 250);
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Produkt 18')).dy, lessThan(statsY));
      expect(tester.getCenter(stats).dy, statsY);
      expect(tester.getCenter(edit).dy, editY);
      await tester.tap(edit);
      expect(edited, isTrue);

      await showProducts(3);
      expect(tester.getCenter(find.text('Produkt 0')).dy, firstY);
      await showProducts(0);
      expect(find.textContaining('Brak produktów'), findsOneWidget);
      expect(tester.getCenter(stats).dy, statsY);
    },
  );

  for (final brightness in Brightness.values) {
    for (final width in [320.0, 390.0, 412.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Ręczne dodawanie: $brightness, $width dp, ×$scale', (
          tester,
        ) async {
          size(tester, width);
          final navigator = GlobalKey<NavigatorState>();
          await tester.pumpWidget(
            MaterialApp(
              navigatorKey: navigator,
              theme: kuchniaTheme(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const AddProductScreen(householdId: 'test'),
            ),
          );

          // Complete the initial lookup as "Dodaj produkt ręcznie" before
          // the platform camera view is built.
          expect(navigator.currentState!.canPop(), isTrue);
          navigator.currentState!.pop(
            const ProductLookupResult(
              status: ProductLookupStatus.notFound,
              barcode: '',
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Wielkość opakowania'), findsOneWidget);
          expect(find.text('Jednostka'), findsOneWidget);
          expect(find.byType(ChoiceChip), findsNWidgets(5));
          expect(find.text('Wybierz datę'), findsOneWidget);
          expect(find.text('Odczytaj datę'), findsNothing);
          expect(find.text('Wyszukaj po kodzie').hitTestable(), findsOneWidget);
          expect(find.text('Zapisz produkt').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Zapisz produkt'));
          await tester.pumpAndSettle();
          expect(find.text('Wpisz nazwę produktu.'), findsOneWidget);
          expect(
            find.text('Wybierz datę ważności lub zaznacz „Bez terminu”.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          tester.view.viewInsets = const FakeViewPadding(bottom: 320);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          expect(find.text('Zapisz produkt').hitTestable(), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(SingleChildScrollView),
              matching: find.text('Wyszukaj po kodzie'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
    'Edycja produktu udostępnia kalendarz bez odczytu daty aparatem',
    (tester) async {
      size(tester, 390);
      await tester.pumpWidget(
        MaterialApp(
          theme: kuchniaTheme(Brightness.light),
          home: const EditProductScreen(
            householdId: 'test',
            productId: 'test',
            initialData: {'productName': 'Mleko', 'quantity': 1, 'unit': 'l'},
          ),
        ),
      );
      expect(find.text('Wybierz datę'), findsOneWidget);
      expect(find.text('Odczytaj datę'), findsNothing);
    },
  );

  testWidgets('Skróty daty i kalendarz zachowują swoje akcje', (tester) async {
    size(tester, 390);
    DateTime? selection;
    var cleared = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: kuchniaTheme(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: ExpirationDateField(
              date: null,
              withoutExpirationDate: false,
              enabled: true,
              onDateSelected: (date) => selection = date,
              onWithoutExpirationDate: () => cleared = true,
            ),
          ),
        ),
      ),
    );
    for (final days in [3, 10, 30, 90]) {
      final now = DateTime.now();
      await tester.tap(find.text('+$days dni'));
      await tester.pumpAndSettle();
      expect(selection, DateTime(now.year, now.month, now.day + days));
    }
    await tester.tap(find.text('Bez terminu'));
    expect(cleared, isTrue);
    await tester.tap(find.text('Wybierz datę'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets(
    'Start i Spiżarnia: pilność i ikona są wspólne, akcja tylko w Spiżarni',
    (tester) async {
      size(tester, 390);
      var opened = 0;
      const name = 'Serek Almette z ziołami (Hochland)';
      await tester.pumpWidget(
        MaterialApp(
          theme: kuchniaTheme(Brightness.light),
          home: Scaffold(
            body: Column(
              children: [
                for (final featured in [true, false])
                  ProductTile(
                    name: name,
                    quantity: '150 g',
                    category: 'Nabiał',
                    imageUrl: null,
                    date: DateTime(2026, 12, 22),
                    days: 2,
                    isSoon: true,
                    featured: featured,
                    dense: !featured,
                    onTap: featured ? null : () => opened++,
                  ),
              ],
            ),
          ),
        ),
      );
      expect(find.byIcon(LucideIcons.cheese), findsNWidgets(2));
      expect(find.byIcon(LucideIcons.chevronRight), findsOneWidget);
      final labels = tester.widgetList<Text>(find.text('Za 2 dni'));
      expect(labels, hasLength(2));
      for (final label in labels) {
        expect(label.style!.color, const Color(0xFF814200));
      }
      await tester.tap(find.text(name).first);
      expect(opened, 0);
      await tester.tap(find.text(name).last);
      expect(opened, 1);
    },
  );

  testWidgets('Dodawanie i wszystkie cztery zakładki pozostają dostępne', (
    tester,
  ) async {
    size(tester, 320);
    final destinations = <int>[];
    var added = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: kuchniaTheme(Brightness.dark),
        home: Scaffold(
          body: AddProductBar(onPressed: () => added = true),
          bottomNavigationBar: AppNavBar(
            selectedIndex: 0,
            onDestinationSelected: destinations.add,
          ),
        ),
      ),
    );
    expect(find.text('Wkrótce'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Przepisy, wkrótce')), findsOneWidget);
    await tester.tap(find.text('Dodaj produkt'));
    for (final label in ['Start', 'Spiżarnia', 'Zakupy', 'Przepisy']) {
      await tester.tap(find.text(label));
    }
    expect(added, isTrue);
    expect(destinations, [0, 1, 2, 3]);
    expect(find.bySemanticsLabel(RegExp('Lista zakupów')), findsOneWidget);
  });

  testWidgets(
    'Długie nazwy, przekroczony termin i brak daty przy powiększeniu 200%',
    (tester) async {
      size(tester, 320);
      const name =
          'Pistacje kalifornijskie prażone i solone w opakowaniu rodzinnym';
      await tester.pumpWidget(
        MaterialApp(
          theme: kuchniaTheme(Brightness.dark),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      for (final days in <int?>[-1, 0, 1, 3, 4, null])
                        ProductTile(
                          name: name,
                          category: 'Inne',
                          dense: true,
                          imageUrl: null,
                          quantity: '2 × 100 g',
                          date: days == null
                              ? null
                              : DateTime(2026, 12, 22 + days),
                          days: days,
                          isSoon: days != null && days >= 0 && days <= 3,
                          onTap: () {},
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text(name), findsNWidgets(6));
      expect(find.byIcon(LucideIcons.triangleAlert), findsOneWidget);
      expect(find.byIcon(LucideIcons.clock), findsNWidgets(3));
      for (final label in [
        '1 dzień po terminie',
        'Termin dzisiaj',
        'Termin jutro',
        'Za 3 dni',
        'Za 4 dni',
        'Bez terminu',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
    },
  );
}
