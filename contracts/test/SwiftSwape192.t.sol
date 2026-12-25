// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {SwiftSwape192} from "../SwiftSwape192.sol";

contract SwiftSwape192Test is Test, PaymentObserver {
    CallbackDollar private gd;
    SwiftSwape192 private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new SwiftSwape192(gd);
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        guest.exec(address(app), abi.encodeCall(app.listItem, ("Lab coat", 100 ether)));
    }

    function testExploitUnauthorizedCall() public {
        expectRevert(another, address(app), abi.encodeCall(app.delist, (1)), "only the seller removes a listing");
        assertEq(app.available(), 1, "listing stays on shelf");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        app.buy(1, 100 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.sold(), 1, "one sale settled");
        assertEq(gd.balanceOf(address(guest)), 10100 ether, "seller received one payment");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.buy(1, 100 ether) {} catch { nestedBlocked = true; }
    }

    

    
}
