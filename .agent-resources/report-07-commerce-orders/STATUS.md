# Status

## Current slice

Slices 1–2 done; `e1a1784` and `9151ea7` (2026-09-30). On `main`.

## Components

| Component | State |
| --- | --- |
| Page `UIPages/OrdersRevenuePage.cs` | done |
| Server `Reports/OrdersRevenue/` | done |
| Client `Client/src/orders-revenue/` | done |
| Unit tests `OrdersRevenue*Tests.cs, StatsAmountFormatterTests.cs, OrderStatusTonesTests.cs` | done |
| Integration tests | none |
| `docs/Usage-Guide.md` "Orders and revenue" | done |
| Shared commerce SQL `Reports/Commerce/` | done |
| Seed `examples/DancingGoat/App_Data/CIRepository/@migrations/simple-stats-seed-05-commerce-orders.sql` | done (local dev DB only) |

## Open checks

- Manual "Done when" checks (visual check in DancingGoat, numbers vs native apps): results not recorded in the repo.
- `examples/DancingGoat/App_Data/CIRepository/@migrations/simple-stats-seed-05-commerce-orders.sql` also seeds report 08 (Customers).

## Pending decisions

- None.
