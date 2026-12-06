# Tricycle-only scope (option B)

Approved 26 Nov 2026. The app is a single-city, single-vehicle tricycle
reference for Cabadbaran City. The change applies to **both audiences**
(LGU personnel and Commuter); the Users switch keeps working and only
changes which tariff is presented.

## Kept

| Surface | Content |
| --- | --- |
| Vehicle | Tricycle only |
| City | Cabadbaran only |
| Ordinances → Laws | SCO 2020-012 (LGU) / C.O. 2026-011 (Commuter) |
| Ordinances → Cabadbaran | 66 LGU rows / 68 Commuter rows |
| Users switch | LGU personnel / Commuter |

The two ordinance tabs are laid out as equal, centred halves of the pill.

Passengers are always priced per head: the pakyaw / special-hire toggle was
removed from Passenger Details and the fare engine no longer multiplies by
the seat cap.

## Removed

- Every other vehicle: habal-habal, skylab, jeepney, multicab, motorela,
  trisikad, bao-bao, modern PUJ, UV Express, provincial bus.
- The LTFRB road-class pricing path (`FareMatrixKind.nationalGuide`,
  `intercityCorridor`) and `FareMatrixSelector._roadClass`.
- 6 national LTFRB guides and 11 intercity corridors from the app data
  pack (`nationalGuides`, `intercity`).
- Ordinances → **Province**, **Intercity** and **Places** windows, plus the
  12-LGU inventory UI they rendered.
- Butuan from the city picker (`assets/data/cities/butuan.json` deleted,
  removed from `app_config.json` and `bundledCityIdentities`).
- The pakyaw / special-hire toggle and the seat-cap multiplication in
  `TripState.calculateFareRange`.

## Notes

- `lgus` and `places` stay in the data pack as provenance (249 barangays,
  12 LGUs). No window reads them now; the Places tab is gone.
- The backend console still serves the full dataset; this change is
  app-scoped.
- Backup taken before the change:
  `FareFair-backup-20261126-2216.zip` (project parent folder).

## Trip history persistence (27 Nov)

Trip records used to live only in memory. They are now written to
`trip_history.json` in the app support directory (newest first, capped at 200)
and restored when TripState starts, so History survives relaunches.
Clearing History deletes the file.


## Receipt analysis follows the audience (27 Nov)

The overcharge reading rebuilds the expected amount from the table that priced
the receipt: the 68-row 24 September matrix for Commuter trips, the 66-row
2020 table for LGU trips. The record's `fareBasis` decides, so switching the
picker after the ride cannot re-price an old receipt. The model packet now carries
the audience and the governing matrix (P13/P11 for Commuter, P9 for LGU), and
the provenance tool reports the matching instrument instead of the 2020 ordinance.

