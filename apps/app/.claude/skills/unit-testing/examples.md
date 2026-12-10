# Unit testing examples

Neutral names (`Item`, `ItemService`, `AppButton`); swap for the project's real types.

## 1. Service test with `ProviderContainer`

`test/data/services/auth_service_test.dart`

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

@GenerateNiceMocks([
  MockSpec<AuthRepository>(),
  MockSpec<UserRepository>(),
])
import 'auth_service_test.mocks.dart';

void main() {
  group('AuthService', () {
    late MockAuthRepository mockAuthRepo;
    late MockUserRepository mockUserRepo;
    late AuthService service;

    setUp(() {
      mockAuthRepo = MockAuthRepository();
      mockUserRepo = MockUserRepository();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepo),
          userRepositoryProvider.overrideWithValue(mockUserRepo),
        ],
      );
      addTearDown(container.dispose);
      service = container.read(authServiceProvider);
    });

    test('login delegates to the auth repository', () async {
      when(mockAuthRepo.login(email: anyNamed('email'), password: anyNamed('password')))
          .thenAnswer((_) async => 'user_123');
      when(mockUserRepo.watchUser(userId: 'user_123'))
          .thenAnswer((_) => Stream.value(TestData.user(id: 'user_123')));

      await service.login(email: 'test@example.com', password: 'pass');

      verify(mockAuthRepo.login(email: 'test@example.com', password: 'pass')).called(1);
    });

    group('error path', () {
      final original = debugPrint;
      setUpAll(() => debugPrint = (String? message, {int? wrapWidth}) {});
      tearDownAll(() => debugPrint = original);

      test('login surfaces InvalidCredentialException', () async {
        when(mockAuthRepo.login(email: anyNamed('email'), password: anyNamed('password')))
            .thenThrow(InvalidCredentialException());
        await expectLater(
          service.login(email: 'a@example.com', password: 'x'),
          throwsA(isA<InvalidCredentialException>()),
        );
      });
    });
  });
}
```

## 2. Async notifier error: listen, don't await

```dart
test('trigger failure puts the controller in AsyncError', () async {
  final container = ProviderContainer(
    overrides: [itemRepositoryProvider.overrideWithValue(mockRepo)],
  );
  addTearDown(container.dispose);

  final subscription = container.listen(itemsControllerProvider, (previous, next) {});
  when(mockRepo.triggerRun(itemId: anyNamed('itemId')))
      .thenAnswer((_) async => throw const ItemRunFailedException());

  container.read(itemsControllerProvider.notifier).triggerRun(itemId: 'i1');
  await Future<void>.value();

  final state = subscription.read();
  expect(state.hasError, isTrue);
  expect(state.error, isA<ItemRunFailedException>());
});
```

`container.listen` stops auto-dispose tearing the provider down mid-test; one microtask tick
lets Riverpod catch the throw. `await container.read(provider.future)` can hang here.

## 3. Widget test with a localized assertion

```dart
testWidgets('shows the empty-field error', (tester) async {
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const LoginScreen(),
  ));

  await tester.tap(find.byType(AppButton));
  await tester.pump();

  final loc = AppLocalizations.of(tester.element(find.byType(LoginScreen)));
  expect(find.textContaining(loc.cannotBeEmpty), findsOneWidget);
});
```

## 4. Repository error test, per-test `debugPrint` silencing

```dart
test('getItem throws ItemNotFoundException when the document is missing', () async {
  final repo = FirestoreItemRepository(firestore: FakeFirebaseFirestore());
  final original = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {};
  try {
    await expectLater(repo.getItem(id: 'missing'), throwsA(isA<ItemNotFoundException>()));
  } finally {
    debugPrint = original;
  }
});
```

`await expectLater` keeps `finally` from restoring `debugPrint` before the future fails.

## 5. 1x1 transparent PNG for `MemoryImage`

`test/utils/test_image_data.dart`

```dart
import 'dart:typed_data';

/// Valid 1x1 transparent PNG. Arbitrary bytes throw "Invalid image data".
final Uint8List kTransparentPixelPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR chunk
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, // 1x1
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, // RGBA, filters
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, // IDAT chunk
  0x54, 0x78, 0x9C, 0x62, 0x00, 0x00, 0x00, 0x02,
  0x00, 0x01, 0xE5, 0x27, 0xDE, 0xFC, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, // IEND chunk
  0x60, 0x82,
]);
```

```dart
testWidgets('renders a MemoryImage', (tester) async {
  await tester.pumpWidget(MaterialApp(home: ItemImage(imageData: kTransparentPixelPng)));
  expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
});
```

## 6. Widget driving a controller

```dart
testWidgets('save button calls the service once', (tester) async {
  final mockService = MockItemService();
  when(mockService.updateItem(item: anyNamed('item'))).thenAnswer((_) async {});

  await tester.pumpWidget(ProviderScope(
    overrides: [itemServiceProvider.overrideWithValue(mockService)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ItemEditScreen(item: TestData.item()),
    ),
  ));

  await tester.tap(find.byType(AppButton));
  await tester.pumpAndSettle();

  verify(mockService.updateItem(item: anyNamed('item'))).called(1);
});
```

## 7. Test data factory

`test/helpers/test_data.dart`

```dart
abstract final class TestData {
  static Item item({
    String id = 'item-1',
    String name = 'Test item',
    String ownerId = 'user-1',
  }) =>
      Item(
        id: id,
        name: name,
        ownerId: ownerId,
        dateCreated: DateTime.utc(2026, 1, 1),
        dateModified: DateTime.utc(2026, 1, 1),
      );

  static AppUser user({String id = 'user-1', String email = 'test@example.com'}) =>
      AppUser(id: id, email: email, dateCreated: DateTime.utc(2026, 1, 1));
}
```

Named parameters with defaults keep each test focused on the field it varies.
