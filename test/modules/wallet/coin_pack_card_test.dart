import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_coin_packs_card.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_checkout.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/widgets/balance_pill.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/widgets/coin_pack_card.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/widgets/coin_pack_grid.dart';

import '../../helpers/pump_app.dart';

CoinPackage _pack(
  int id,
  int coins,
  int bonus, {
  String? label,
  String? imageUrl,
}) => CoinPackage(
  id: id,
  code: 'P$id',
  name: 'Pack $id',
  coins: coins,
  bonusCoins: bonus,
  totalCoins: coins + bonus,
  priceMinor: 47999,
  currency: 'INR',
  label: label,
  imageUrl: imageUrl,
);

const _playPack = CoinPackage(
  id: 1,
  code: 'P1',
  name: 'Pack 1',
  coins: 100,
  bonusCoins: 0,
  totalCoins: 100,
  priceMinor: 47999,
  currency: 'INR',
  playProductId: 'coins_100',
);

const _product = PlayProduct(
  productId: 'coins_100',
  formattedPrice: '₹500.00',
  priceMicros: 500000000,
  currencyCode: 'INR',
);

List<CoinPackage> _packs(int n) => [
  for (var i = 0; i < n; i++) _pack(i + 1, 100 * (i + 1), 0),
];

Future<void> _pumpCard(
  WidgetTester tester,
  CoinPackage pack, {
  VoidCallback? onBuy,
  bool busy = false,
}) => pumpApp(
  tester,
  Center(
    child: SizedBox(
      width: 112,
      height: 170,
      child: CoinPackCard(package: pack, onBuy: onBuy, busy: busy),
    ),
  ),
);

void main() {
  group('bonus line', () {
    testWidgets('shows the percent, floored', (tester) async {
      await _pumpCard(tester, _pack(1, 500, 625), onBuy: () {});
      expect(find.text('1,125'), findsOneWidget);
      expect(find.text('125% More'), findsOneWidget);
      expect(find.text('₹479.99'), findsOneWidget);

      await _pumpCard(tester, _pack(1, 300, 100), onBuy: () {});
      expect(find.text('33% More'), findsOneWidget);
    });

    testWidgets('shows +N bonus under 1 percent', (tester) async {
      await _pumpCard(tester, _pack(1, 1000, 5), onBuy: () {});
      expect(find.text('+5 bonus'), findsOneWidget);
      expect(find.textContaining('% More'), findsNothing);
    });

    testWidgets('shows nothing without a bonus', (tester) async {
      await _pumpCard(tester, _pack(1, 100, 0), onBuy: () {});
      expect(find.textContaining('More'), findsNothing);
      expect(find.textContaining('bonus'), findsNothing);
    });
  });

  group('tiers', () {
    List<int> tiers(int n) => coinPackTiers(_packs(n));

    test('1, 3, 6 and 8 packs', () {
      expect(tiers(1), [1]);
      expect(tiers(3), [1, 4, 6]);
      expect(tiers(6), [1, 2, 3, 4, 5, 6]);
      expect(tiers(8), [1, 2, 2, 3, 4, 5, 5, 6]);
    });

    test('ranks by total coins, stable, in input order', () {
      final list = [_pack(1, 300, 0), _pack(2, 100, 0), _pack(3, 100, 0)];
      expect(coinPackTiers(list), [6, 1, 4]);
    });

    testWidgets('the tile asks for its tier picture', (tester) async {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        Center(
          child: SizedBox(
            width: 112,
            height: 170,
            child: CoinPackCard(
              package: _pack(1, 100, 0),
              tier: 4,
              onBuy: () {},
            ),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(
        (image.image as AssetImage).assetName,
        'assets/images/coin_packs/tier_4.webp',
      );
    });
  });

  group('picture', () {
    const url = 'https://cdn.example.com/coins/p1.png?v=1';

    Iterable<Image> images(WidgetTester tester) =>
        tester.widgetList<Image>(find.byType(Image));

    testWidgets('uses the tier asset when imageUrl is null', (tester) async {
      await _pumpCard(tester, _pack(1, 100, 0), onBuy: () {});
      final list = images(tester).toList();
      expect(list, hasLength(1));
      expect(list.single.image, isA<AssetImage>());
    });

    testWidgets('uses a network image when imageUrl is set', (tester) async {
      await _pumpCard(tester, _pack(1, 100, 0, imageUrl: url), onBuy: () {});
      final network = images(tester).where((i) => i.image is ResizeImage);
      expect(network, hasLength(1));
      final resize = network.single.image as ResizeImage;
      // Decoded to fit a tile-sized square, never an unbounded side.
      expect(resize.policy, ResizeImagePolicy.fit);
      expect(resize.width, isNotNull);
      expect(resize.height, isNotNull);
      final provider = resize.imageProvider;
      expect(provider, isA<NetworkImage>());
      expect((provider as NetworkImage).url, url);
      expect(network.single.fit, BoxFit.contain);
      expect(network.single.excludeFromSemantics, isTrue);
    });

    testWidgets('shows the tier asset while the upload loads', (tester) async {
      await _pumpCard(tester, _pack(1, 100, 0, imageUrl: url), onBuy: () {});
      // No frame yet: the network Image builds the tier asset as placeholder.
      final assets = images(tester).where((i) => i.image is AssetImage);
      expect(assets, hasLength(1));
    });

    testWidgets('falls back to the tier asset when the upload fails', (
      tester,
    ) async {
      // The test binding answers every HTTP request with an error.
      await _pumpCard(tester, _pack(1, 100, 0, imageUrl: url), onBuy: () {});
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump();
      final assets = images(tester).where((i) => i.image is AssetImage);
      expect(assets, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });

  group('badge', () {
    IconData? badgeIcon(WidgetTester tester) => tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.icon)
        .firstWhere(
          (i) => i != Icons.monetization_on_rounded,
          orElse: () => null,
        );

    test('icon choice', () {
      expect(
        coinPackBadgeIcon('Hot deal'),
        Icons.local_fire_department_rounded,
      );
      expect(coinPackBadgeIcon('MOST POPULAR'), Icons.star_rounded);
      expect(coinPackBadgeIcon('Best value'), Icons.auto_awesome_rounded);
    });

    testWidgets('shows the label with its icon', (tester) async {
      await _pumpCard(
        tester,
        _pack(1, 100, 0, label: 'Trending'),
        onBuy: () {},
      );
      expect(find.text('Trending'), findsOneWidget);
      expect(badgeIcon(tester), Icons.local_fire_department_rounded);
    });

    testWidgets('no label, no badge', (tester) async {
      await _pumpCard(tester, _pack(1, 100, 0), onBuy: () {});
      expect(badgeIcon(tester), isNull);
    });
  });

  group('buying', () {
    testWidgets('tapping the price or the tile calls onBuy', (tester) async {
      var taps = 0;
      await _pumpCard(tester, _pack(1, 100, 0), onBuy: () => taps++);
      await tester.tap(find.text('₹479.99'));
      await tester.tap(find.text('100'));
      expect(taps, 2);
    });

    testWidgets('disabled without onBuy', (tester) async {
      await _pumpCard(tester, _pack(1, 100, 10));
      expect(
        tester.widget<Opacity>(find.byType(Opacity).first).opacity,
        lessThan(1),
      );
      await tester.tap(find.text('₹479.99'));
      expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
    });

    testWidgets('busy shows a progress indicator instead of the price', (
      tester,
    ) async {
      await _pumpCard(tester, _pack(1, 100, 0), busy: true);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('₹479.99'), findsNothing);
    });

    testWidgets('one button with a descriptive label', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, _pack(1, 500, 625), onBuy: () {});
      expect(
        find.bySemanticsLabel('1,125 coins, 125% More, ₹479.99'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('grid', () {
    test('columns', () {
      expect(coinPackColumns(360), 3);
      expect(coinPackColumns(599), 3);
      expect(coinPackColumns(600), 4);
      expect(coinPackColumns(1200), 6);
    });

    testWidgets('lays tiles out three per row on a phone', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        SingleChildScrollView(
          child: CoinPackGrid(packages: _packs(4), onBuy: (_) {}),
        ),
      );
      final cards = find.byType(CoinPackCard);
      expect(cards, findsNWidgets(4));
      final y = [for (var i = 0; i < 4; i++) tester.getTopLeft(cards.at(i)).dy];
      expect(y[0], y[1]);
      expect(y[1], y[2]);
      expect(y[3], greaterThan(y[0]));
    });
  });

  group('balance pill', () {
    testWidgets('shows the balance or a dash', (tester) async {
      await pumpApp(tester, const BalancePill(balance: 1234));
      expect(find.text('1,234'), findsOneWidget);
      await pumpApp(tester, const BalancePill(balance: null));
      expect(find.text('—'), findsOneWidget);
    });
  });

  group('Play prices', () {
    CoinPackage playPack(int id, String? product) => CoinPackage(
      id: id,
      code: 'P$id',
      name: 'Pack $id',
      coins: 100,
      bonusCoins: 0,
      totalCoins: 100,
      priceMinor: 4700 + id,
      currency: 'INR',
      playProductId: product,
    );

    testWidgets('the card shows the Play price instead of the server one', (
      tester,
    ) async {
      await pumpApp(
        tester,
        Center(
          child: SizedBox(
            width: 112,
            height: 170,
            child: CoinPackCard(
              package: playPack(1, 'coins_a'),
              onBuy: () {},
              playPrice: '₹45.00',
            ),
          ),
        ),
      );
      expect(find.text('₹45.00'), findsOneWidget);
      expect(find.text('₹47.01'), findsNothing);
    });

    testWidgets('the grid prices and gates packs by the Play products', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bought = <int>[];
      await pumpApp(
        tester,
        SingleChildScrollView(
          child: CoinPackGrid(
            packages: [
              playPack(1, 'coins_a'),
              playPack(2, 'coins_missing'),
              playPack(3, null),
            ],
            onBuy: (pack) => bought.add(pack.id),
            playProducts: const {
              'coins_a': PlayProduct(
                productId: 'coins_a',
                formattedPrice: '₹45.00',
                priceMicros: 45000000,
                currencyCode: 'INR',
              ),
            },
          ),
        ),
      );
      expect(find.text('₹45.00'), findsOneWidget);
      // The packs Play does not sell show no price and cannot be bought.
      expect(find.text('₹47.02'), findsNothing);
      expect(find.text('₹47.03'), findsNothing);
      expect(find.text('—'), findsNWidgets(2));

      await tester.tap(find.text('—').first);
      await tester.tap(find.text('—').last);
      expect(bought, isEmpty);
      await tester.tap(find.text('₹45.00'));
      expect(bought, [1]);
    });

    testWidgets('without Play products the server prices stay buyable', (
      tester,
    ) async {
      final bought = <int>[];
      await pumpApp(
        tester,
        SingleChildScrollView(
          child: CoinPackGrid(
            packages: [playPack(1, 'coins_a')],
            onBuy: (pack) => bought.add(pack.id),
          ),
        ),
      );
      await tester.tap(find.text('₹47.01'));
      expect(bought, [1]);
    });
  });

  group('price per path', () {
    Widget grid(Map<String, PlayProduct>? products) => SingleChildScrollView(
      child: CoinPackGrid(
        packages: [_playPack],
        onBuy: (_) {},
        playProducts: products,
      ),
    );
    Widget home(PlayCheckout? play) => BoyHomeCoinPacksCard(
      packs: [_playPack],
      onOpenWallet: () {},
      onBuy: (_) {},
      play: play,
    );

    testWidgets('wallet and random tiles', (tester) async {
      await pumpApp(tester, grid(null));
      await tester.pumpAndSettle();
      expect(find.text('₹479.99'), findsOneWidget);

      await pumpApp(tester, grid(const {}));
      await tester.pumpAndSettle();
      expect(find.text('—'), findsOneWidget);
      expect(find.text('₹479.99'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('Price not available yet')),
        findsOne,
      );

      await pumpApp(tester, grid(const {'coins_100': _product}));
      await tester.pumpAndSettle();
      expect(find.text('₹500.00'), findsOneWidget);
      expect(find.text('₹479.99'), findsNothing);
    });

    testWidgets('home tiles', (tester) async {
      await pumpApp(tester, home(null));
      expect(find.text('100 coins · ₹479.99'), findsOneWidget);

      await pumpApp(tester, home(const PlayCheckout()));
      expect(find.text('100 coins · —'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Price not available yet')),
        findsOne,
      );

      await pumpApp(tester, home(const PlayCheckout({'coins_100': _product})));
      expect(find.text('100 coins · ₹500.00'), findsOneWidget);
    });
  });
}
