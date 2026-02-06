//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;
import "./DeployHelpers.s.sol";
import { DeployCLAWDCrowdfund } from "./DeployCLAWDCrowdfund.s.sol";
contract DeployScript is ScaffoldETHDeploy {
  function run() external { DeployCLAWDCrowdfund d = new DeployCLAWDCrowdfund(); d.run(); }
}
