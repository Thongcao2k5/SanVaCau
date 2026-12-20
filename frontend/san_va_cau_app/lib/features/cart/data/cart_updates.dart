import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/storage/local_stage_cache.dart';
import '../models/cart.dart';

class CartUpdates {
  static const String cacheKey = 'cart_data';
  static Cart? latest;
  static final quantity = ValueNotifier<int>(0);
  static final revision = ValueNotifier<int>(0);
  static Future<void>? lastPersist;

  static Cart publish(Cart cart, {bool changed = false, bool persist = true}) {
    latest = cart;
    quantity.value = cart.items.fold(0, (sum, item) => sum + item.quantity);
    if (changed) revision.value++;
    if (persist) {
      lastPersist = LocalStageCache.writeMap(cacheKey, cart.toJson());
      unawaited(lastPersist);
    }
    return cart;
  }

  static void reset() {
    latest = null;
    quantity.value = 0;
    revision.value++;
    lastPersist = LocalStageCache.remove(cacheKey);
    unawaited(lastPersist);
  }
}
