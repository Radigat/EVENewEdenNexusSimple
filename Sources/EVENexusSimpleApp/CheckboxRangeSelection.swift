import Foundation

/// Checkbox selection of a table with bulk actions (trade logbook, production
/// overview from ESI jobs): a click toggles one row, a Shift click gives the
/// visible range from the last clicked row the same new state. Rows a filter
/// hides are never part of a range.
enum CheckboxRangeSelection {
  static func toggled<ID: Hashable>(
    _ id: ID,
    isOn: Bool,
    extendingRange: Bool,
    anchor: ID?,
    orderedIDs: [ID],
    selection: Set<ID>
  ) -> Set<ID> {
    var ids = [id]
    if extendingRange, let anchor,
      let from = orderedIDs.firstIndex(of: anchor),
      let to = orderedIDs.firstIndex(of: id)
    {
      ids = Array(orderedIDs[min(from, to)...max(from, to)])
    }
    var result = selection
    if isOn {
      result.formUnion(ids)
    } else {
      result.subtract(ids)
    }
    return result
  }
}

/// The logbook's name of the shared selection.
typealias TradeLogbookSelection = CheckboxRangeSelection
