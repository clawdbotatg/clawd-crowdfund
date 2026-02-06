// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title CLAWDCrowdfund
 * @notice Crowdfunding campaigns. Fund with CLAWD.
 *         Goal met → creator gets funds (3% burned). Goal missed → refund.
 */
contract CLAWDCrowdfund is ReentrancyGuard {
    using SafeERC20 for IERC20;

    IERC20 public immutable clawd;
    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;

    uint256 public constant BURN_BPS = 300; // 3%
    uint256 public nextCampaignId;
    uint256 public totalBurned;
    uint256 public totalRaised;

    struct Campaign {
        address creator;
        string title;
        uint256 goal;
        uint256 raised;
        uint256 deadline;
        bool claimed;
        bool cancelled;
    }

    mapping(uint256 => Campaign) public campaigns;
    mapping(uint256 => mapping(address => uint256)) public contributions;

    event CampaignCreated(uint256 indexed id, address indexed creator, string title, uint256 goal, uint256 deadline);
    event Funded(uint256 indexed id, address indexed funder, uint256 amount);
    event Claimed(uint256 indexed id, uint256 amount, uint256 burned);
    event Refunded(uint256 indexed id, address indexed funder, uint256 amount);

    constructor(address _clawd) {
        clawd = IERC20(_clawd);
    }

    function create(string calldata title, uint256 goal, uint256 duration) external returns (uint256) {
        require(bytes(title).length > 0 && bytes(title).length <= 100, "Title 1-100");
        require(goal >= 10_000 * 1e18, "Min 10K goal");
        require(duration >= 1 days && duration <= 90 days, "1-90 days");

        uint256 id = nextCampaignId++;
        campaigns[id] = Campaign({
            creator: msg.sender, title: title, goal: goal,
            raised: 0, deadline: block.timestamp + duration,
            claimed: false, cancelled: false
        });

        emit CampaignCreated(id, msg.sender, title, goal, block.timestamp + duration);
        return id;
    }

    function fund(uint256 id, uint256 amount) external nonReentrant {
        Campaign storage c = campaigns[id];
        require(c.deadline > 0 && !c.cancelled, "Invalid");
        require(block.timestamp < c.deadline, "Ended");
        require(amount > 0, "Amount > 0");

        clawd.safeTransferFrom(msg.sender, address(this), amount);
        c.raised += amount;
        contributions[id][msg.sender] += amount;

        emit Funded(id, msg.sender, amount);
    }

    function claim(uint256 id) external nonReentrant {
        Campaign storage c = campaigns[id];
        require(msg.sender == c.creator, "Not creator");
        require(!c.claimed, "Already claimed");
        require(c.raised >= c.goal, "Goal not met");

        c.claimed = true;
        uint256 burnAmt = (c.raised * BURN_BPS) / 10000;
        uint256 payout = c.raised - burnAmt;

        if (burnAmt > 0) { clawd.safeTransfer(DEAD, burnAmt); totalBurned += burnAmt; }
        clawd.safeTransfer(c.creator, payout);
        totalRaised += c.raised;

        emit Claimed(id, payout, burnAmt);
    }

    function refund(uint256 id) external nonReentrant {
        Campaign storage c = campaigns[id];
        require(block.timestamp >= c.deadline || c.cancelled, "Not ended");
        require(c.raised < c.goal || c.cancelled, "Goal met");
        require(!c.claimed, "Already claimed");

        uint256 amt = contributions[id][msg.sender];
        require(amt > 0, "No contribution");
        contributions[id][msg.sender] = 0;
        clawd.safeTransfer(msg.sender, amt);

        emit Refunded(id, msg.sender, amt);
    }

    function cancel(uint256 id) external {
        Campaign storage c = campaigns[id];
        require(msg.sender == c.creator, "Not creator");
        require(!c.claimed, "Already claimed");
        c.cancelled = true;
    }
}
