// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodEscrow} from "./goodbuild/GoodEscrow.sol";
import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error InvalidListing();
error BuyerOrPriceMismatch();
error OnlySellerMayDelist();
error UnknownListing();
error ListingUnavailable();

contract ShelfSettlement is GoodEscrow {
    constructor(IERC20 gd_) GoodEscrow(gd_) {}
}

contract SwiftSwape192 is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;
    struct Entry {
        uint256 id;
        string title;
        address person;
        uint256 amount;
        uint8 state;
    }

    IERC20 public immutable gd;
    ShelfSettlement public immutable settlement;
    Entry[] private shelf;
    uint256 public available;
    uint256 public sold;
    event Sale(uint256 indexed id, address indexed buyer, address indexed seller, uint256 escrowId);

    constructor(IERC20 gd_) {
        gd = gd_;
        settlement = new ShelfSettlement(gd_);
    }

    function listItem(string calldata title, uint256 asking) external {
        if (!(bytes(title).length > 0 && bytes(title).length <= 96 && asking > 0)) revert InvalidListing();
        shelf.push(Entry(shelf.length + 1, title, _msgSender(), asking, 0));
        ++available;
    }

    function buy(uint256 id, uint256 expectedPrice) external nonReentrant {
        Entry storage item = _listed(id);
        if (!(item.person != _msgSender() && item.amount == expectedPrice)) revert BuyerOrPriceMismatch();
        item.state = 1;
        --available;
        ++sold;
        gd.safeTransferFrom(_msgSender(), address(this), item.amount);
        gd.forceApprove(address(settlement), item.amount);
        uint256 escrowId = settlement.createDeal(item.person, address(0), item.amount, 0);
        settlement.release(escrowId);
        emit Sale(id, _msgSender(), item.person, escrowId);
    }

    function delist(uint256 id) external {
        Entry storage item = _listed(id);
        if (item.person != _msgSender()) revert OnlySellerMayDelist();
        item.state = 2;
        --available;
    }

    function _listed(uint256 id) private view returns (Entry storage item) {
        if (!(id > 0 && id <= shelf.length)) revert UnknownListing();
        item = shelf[id - 1];
        if (item.state != 0) revert ListingUnavailable();
    }

    function dashboard(address) external view returns (uint256[4] memory m, Entry[] memory rows) {
        m = [available, sold, shelf.length, 0];
        uint256 size = shelf.length < 8 ? shelf.length : 8;
        rows = new Entry[](size);
        for (uint256 i; i < size; ++i) rows[i] = shelf[shelf.length - 1 - i];
    }
}
