import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/domain/streak/freeze_inventory.dart';

FreezeEvent grant(String t) => FreezeEvent(timestamp: t, isGrant: true);
FreezeEvent use(String t) => FreezeEvent(timestamp: t, isGrant: false);

void main() {
  test('starts with the initial number', () {
    expect(computeFreezeStock(initial: 2, maxStored: 5, events: []), 2);
  });

  test('initial is never above the maximum', () {
    expect(computeFreezeStock(initial: 9, maxStored: 3, events: []), 3);
  });

  test('negative numbers become zero', () {
    expect(computeFreezeStock(initial: -4, maxStored: -1, events: []), 0);
  });

  test('earning adds one, using takes one', () {
    final int stock = computeFreezeStock(
      initial: 1,
      maxStored: 5,
      events: [grant('2026-12-01'), use('2026-12-02'), use('2026-12-03')],
    );
    expect(stock, 0);
  });

  test('earning never goes above the maximum', () {
    final int stock = computeFreezeStock(
      initial: 2,
      maxStored: 3,
      events: [grant('1'), grant('2'), grant('3')],
    );
    expect(stock, 3);
  });

  test('earning at the maximum is lost, using afterwards leaves max - 1', () {
    final int stock = computeFreezeStock(
      initial: 3,
      maxStored: 3,
      events: [grant('1'), use('2')],
    );
    expect(stock, 2);
  });

  test('events are applied in time order, not list order', () {
    final int stock = computeFreezeStock(
      initial: 0,
      maxStored: 5,
      events: [use('2'), grant('1')],
    );
    expect(stock, 0);
  });

  test('using with an empty stock does nothing', () {
    expect(
      computeFreezeStock(initial: 0, maxStored: 5, events: [use('1')]),
      0,
    );
  });
}
