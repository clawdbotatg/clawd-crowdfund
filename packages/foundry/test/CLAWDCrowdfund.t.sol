// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
import "../contracts/CLAWDCrowdfund.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MockCLAWD is ERC20 {
    constructor() ERC20("CLAWD","CLAWD") { _mint(msg.sender, 100e27); }
}

contract CLAWDCrowdfundTest is Test {
    CLAWDCrowdfund public cf;
    MockCLAWD public clawd;
    address creator = address(0xBEEF);
    address alice = address(0xA11CE);
    address constant DEAD = 0x000000000000000000000000000000000000dEaD;
    uint256 constant GOAL = 1_000_000 * 1e18;

    function setUp() public {
        clawd = new MockCLAWD();
        cf = new CLAWDCrowdfund(address(clawd));
        clawd.transfer(alice, 10e24);
        vm.prank(alice); clawd.approve(address(cf), type(uint256).max);
    }

    function test_Create() public {
        vm.prank(creator);
        uint256 id = cf.create("Build something", GOAL, 30 days);
        assertEq(id, 0);
        (address c,, uint256 g,, uint256 dl,,) = cf.campaigns(0);
        assertEq(c, creator); assertEq(g, GOAL);
    }

    function test_FundAndClaim() public {
        vm.prank(creator); cf.create("Project", GOAL, 30 days);
        vm.prank(alice); cf.fund(0, GOAL);
        uint256 creatorBefore = clawd.balanceOf(creator);
        uint256 deadBefore = clawd.balanceOf(DEAD);
        vm.prank(creator); cf.claim(0);
        uint256 burn = GOAL * 300 / 10000;
        assertEq(clawd.balanceOf(creator), creatorBefore + GOAL - burn);
        assertEq(clawd.balanceOf(DEAD), deadBefore + burn);
    }

    function test_Refund() public {
        vm.prank(creator); cf.create("Project", GOAL, 1 days);
        vm.prank(alice); cf.fund(0, GOAL / 2); // Under goal
        vm.warp(block.timestamp + 2 days);
        uint256 before = clawd.balanceOf(alice);
        vm.prank(alice); cf.refund(0);
        assertEq(clawd.balanceOf(alice), before + GOAL / 2);
    }

    function test_RevertClaimUnderGoal() public {
        vm.prank(creator); cf.create("Project", GOAL, 30 days);
        vm.prank(alice); cf.fund(0, GOAL / 2);
        vm.prank(creator);
        vm.expectRevert("Goal not met");
        cf.claim(0);
    }

    function test_RevertFundAfterDeadline() public {
        vm.prank(creator); cf.create("Project", GOAL, 1 days);
        vm.warp(block.timestamp + 2 days);
        vm.prank(alice);
        vm.expectRevert("Ended");
        cf.fund(0, GOAL);
    }

    function test_Cancel() public {
        vm.prank(creator); cf.create("Project", GOAL, 30 days);
        vm.prank(alice); cf.fund(0, GOAL / 2);
        vm.prank(creator); cf.cancel(0);
        uint256 before = clawd.balanceOf(alice);
        vm.prank(alice); cf.refund(0);
        assertEq(clawd.balanceOf(alice), before + GOAL / 2);
    }
}
