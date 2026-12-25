// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// GoodBuild template: escrow deals in one ERC-20 such as G$. A payer locks an amount for a payee; the payer (or the arbiter) releases it to the payee; the payee (or the arbiter) can refund it; the payer can take it back after the deadline if it was never released.
/// Built from audited OpenZeppelin parts and tested by GoodBuild. Inherit it; don't copy or edit it.

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {GoodBuildContext} from "./GoodBuildContext.sol";

abstract contract GoodEscrow is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    enum Status {
        None,
        Funded,
        Released,
        Refunded
    }

    struct Deal {
        address payer;
        address payee;
        address arbiter;
        uint256 amount;
        uint64 deadline;
        Status status;
    }

    IERC20 public immutable token;
    uint256 public dealCount;
    mapping(uint256 => Deal) private deals;
    mapping(address => uint256[]) private dealsOfUser;

    error ZeroAmount();
    error ZeroAddress();
    error SelfDeal();
    error NotFunded();
    error NotAllowed();
    error DeadlineInPast();

    event DealCreated(uint256 indexed id, address indexed payer, address indexed payee, address arbiter, uint256 amount, uint64 deadline);
    event Released(uint256 indexed id, address indexed by);
    event Refunded(uint256 indexed id, address indexed by);

    constructor(IERC20 token_) {
        if (address(token_) == address(0)) revert ZeroAddress();
        token = token_;
    }

    /// Approve token for amount first. arbiter may be address(0) (no arbiter); deadline 0 means none.
    function createDeal(address payee, address arbiter, uint256 amount, uint64 deadline) external nonReentrant returns (uint256 id) {
        if (amount == 0) revert ZeroAmount();
        if (payee == address(0)) revert ZeroAddress();
        if (payee == _msgSender() || arbiter == _msgSender() || arbiter == payee) revert SelfDeal();
        if (deadline != 0 && deadline <= block.timestamp) revert DeadlineInPast();
        id = ++dealCount;
        deals[id] = Deal(_msgSender(), payee, arbiter, amount, deadline, Status.Funded);
        dealsOfUser[_msgSender()].push(id);
        dealsOfUser[payee].push(id);
        if (arbiter != address(0)) dealsOfUser[arbiter].push(id);
        token.safeTransferFrom(_msgSender(), address(this), amount);
        emit DealCreated(id, _msgSender(), payee, arbiter, amount, deadline);
    }

    /// The payer or the arbiter pays the payee.
    function release(uint256 id) external nonReentrant {
        Deal storage d = deals[id];
        if (d.status != Status.Funded) revert NotFunded();
        if (_msgSender() != d.payer && (d.arbiter == address(0) || _msgSender() != d.arbiter)) revert NotAllowed();
        d.status = Status.Released;
        token.safeTransfer(d.payee, d.amount);
        emit Released(id, _msgSender());
    }

    /// The payee or the arbiter returns the money; the payer can take it back once the deadline has passed.
    function refund(uint256 id) external nonReentrant {
        Deal storage d = deals[id];
        if (d.status != Status.Funded) revert NotFunded();
        bool late = d.deadline != 0 && block.timestamp > d.deadline;
        bool allowed = _msgSender() == d.payee || (d.arbiter != address(0) && _msgSender() == d.arbiter) || (_msgSender() == d.payer && late);
        if (!allowed) revert NotAllowed();
        d.status = Status.Refunded;
        token.safeTransfer(d.payer, d.amount);
        emit Refunded(id, _msgSender());
    }

    function getDeal(uint256 id) external view returns (Deal memory) {
        return deals[id];
    }

    function dealsOf(address user) external view returns (uint256[] memory) {
        return dealsOfUser[user];
    }
}
