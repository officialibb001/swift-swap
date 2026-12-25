import { SwiftSwape192Abi, SwiftSwape192Address } from "../contracts";
import { chain } from "../lib/chain";
import { toHex } from "viem";
import type { Action, Field, Snapshot } from "./types";
import { amount, integer, text, walletAddress } from "./types";

export const address = SwiftSwape192Address[chain.id];
export const abi = SwiftSwape192Abi;
export const display = {
  "note": "Payment settles to the seller immediately. Check the item in person before paying. The sale record is public and pickup is arranged off-chain.",
  "empty": "The shelf is bare. Give a book or lab coat a new owner.",
  "ledger": "New on the shelf",
  "actionTitle": "List or buy",
  "metricLabels": [
    "Available items",
    "Sales completed"
  ],
  "rowUnit": "gd",
  "states": [
    "Available",
    "Sold",
    "Removed"
  ],
  "mark": "▤"
};
export function actions(data: Snapshot, account: string): Action[] {
  const result: Action[] = [{ button: "List item", done: "Item listed", method: "listItem",
    fields: [{ key: "title", label: "Title", kind: "text" }, { key: "amount", label: "Amount (G$)", kind: "amount", example: "100" }], args: (v) => [text(v.title), amount(v.amount)] }];
  if (data.metrics[0]) result.push(
    { button: "Buy listed item", done: "Item purchased", method: "buy", fields: [{ key: "id", label: "Record number", kind: "integer", example: "1" },
      { key: "amount", label: "Listed price (G$)", kind: "amount" }],
      args: (v) => [integer(v.id), amount(v.amount)], spend: (v) => amount(v.amount), detail: "Use the price and record number shown on the shelf." },
    { button: "Remove my listing", done: "Listing removed", method: "delist", fields: [{ key: "id", label: "Record number", kind: "integer", example: "1" }], args: (v) => [integer(v.id)] });
  return result;
}
