// SPDX-License-Identifier: MIT

/*
    Gateway Contract
*/
/// @title Gateway Contract
/// @author @aurealarcon aurelianoa.eth
/// @notice The contract responsible to manage subscriptions


pragma solidity ^0.8.17;

import { ArrayManager } from "./Helpers/ArrayManager.sol";
import { Authorized } from "@privylabs/authorized/contracts/Authorized.sol";
import { IChannel } from "@aurelianoa/iris-channels/contracts/channel/IChannel.sol";

contract Gateway is Authorized, ArrayManager {

    /// struct to store plan's info
    struct Plan {
        uint256 price;
        uint256 qty;
        bool active; 
    }

    struct Network {
        bool status;
        string version;
    }

    struct RegisteredNetwork {
        bool status;
        address[] emitters;
    }

    struct Usage {
        uint256 used;
        uint256 total;
    }

    /// mapping of plan id and plan
    mapping(string => Plan) public plans;

    /// mapping of wallet address to RegisteredNetwork
    mapping(address => mapping (address => RegisteredNetwork)) public registeredNetworks;

    /// mapping of wallet address and usage
    mapping(address => Usage) public usage;

    /// mapping to register networks
    mapping(address => Network) public networks;

    ///Events
    event PlanCreated(string indexed planId, uint256 price, uint256 qty);
    event NetworkRegistered(address indexed network, string version);
    event ChannelRegistered(address indexed owner, address indexed network, address indexed emitter);
    event WalletSubscribed(address indexed susbcriber, string planId);

    /// Errors
    error PlanDoesNotExist();
    error PlanNotActive();
    error SubscriptionNotActive();
    error SubscriptionExpired();
    error AlreadySubscribedToCurrentActivePlan();
    error NotUsageLeft();
    error NetworkAlreadyRegistered();
    error NetworkNotActive();
    error EmitterAlreadyRegisteredToNetwork(address, address);

    /// modifiers
    modifier planExists(string memory planId) {
        if(!plans[planId].active) revert PlanDoesNotExist();

        _;
    }

    modifier onlyActiveSubscription(address susbcriber) {
        if(checkUsageLeft(susbcriber) <= 0) revert NotUsageLeft();

        _;
    }

    modifier onlySubscribed(address broadcaster, address susbcriber) {
        RegisteredNetwork memory network = registeredNetworks[msg.sender][broadcaster];
        if(network.emitters.length == 0) revert SubscriptionNotActive();
    
        _;
    }

    modifier updateSubscriptionUsage(address susbcriber) {
        _;

        usage[susbcriber].used += 1;
    }

    /// Admin functions

    /// function to create a new plan
    /// @param planId The id of the plan
    /// @param price The price of the plan
    /// @param qty The number of channels of the plan
    function createPlan(string memory planId, uint256 price, uint256 qty) external onlyAuthorizedAdmin {
        plans[planId] = Plan(price, qty, true);

        emit PlanCreated(planId, price, qty);
    }

    ///internal function to set plan's info
    /// @param planId The id of the plan
    /// @param plan The plan object
    function setPlan(string memory planId, Plan memory plan) internal {
        plans[planId] = plan;
    }

    /// external function to update a plan's price
    /// @param planId The id of the plan
    /// @param price The new price of the plan
    function updatePlanPrice(string memory planId, uint256 price) external onlyAuthorizedAdmin {
        Plan memory plan = plans[planId];
        /// update the plan object
        plan.price = price;
        setPlan(planId, plan);
    }

    /// external function to update a plan's channels quantity
    /// @param planId The id of the plan
    /// @param qty The new channels quantity of the plan
    function updatePlanChannelsQty(string memory planId, uint256 qty) external onlyAuthorizedAdmin {
        Plan memory plan = plans[planId];
        /// update the plan object
        plan.qty = qty;
        setPlan(planId, plan);
    }

    /// external function to update a plan's status
    /// @param planId The id of the plan
    /// @param active The new status of the plan
    function updatePlanStatus(string memory planId, bool active) external onlyAuthorizedOperator {
        Plan memory plan = plans[planId];
        /// update the plan object
        plan.active = active;
        setPlan(planId, plan);
    }

    /// register a network
    /// @param networkAddress The address of the network
    /// @param status The status of the network
    /// @param version The version of the network
    function registerNetwork(address networkAddress, bool status, string memory version) external onlyAuthorizedAdmin {
        networks[networkAddress] = Network(status, version);

        emit NetworkRegistered(networkAddress, version);
    }

    /// function to subscribe a wallet to a plan
    /// @param planId The id of the plan
    function subscribe(string memory planId) external payable {
        /// get the plan by planId
        Plan memory plan = plans[planId];
        /// check that the plan exists
        if(plan.price == 0) revert PlanDoesNotExist();
        /// check that the plan is active
        if(!plan.active) revert PlanNotActive();
        /// check that the plan's price is equal to the amount sent
        require(plan.price == msg.value, "Gateway: The amount sent is not equal to the plan's price");
        
        /// increase the usage of the subscriber
        Usage storage _usage = usage[msg.sender];

        _usage.total += plan.qty;

        emit WalletSubscribed(msg.sender, planId);
    }

    /// TODO: Rework the unsubscribe option

    /// Create a channel on Iris contract
    /// @param broadcaster The address of the broadcaster
    /// @param emitter The address of the emitter
    /// @param listeners The addresses of the listeners
    function createChannel(address broadcaster, address emitter, address[] memory listeners) onlyActiveSubscription(msg.sender) updateSubscriptionUsage(msg.sender) external {
        // check if network is active
        if(!getNetworkStatus(broadcaster)) revert NetworkNotActive();

        RegisteredNetwork storage myNetwork = registeredNetworks[msg.sender][broadcaster];

        bool found = isInArray(myNetwork.emitters, emitter);
        if(found) revert EmitterAlreadyRegisteredToNetwork(broadcaster, emitter);
        registeredNetworks[msg.sender][broadcaster].emitters.push(emitter);
        
        IChannel channel = IChannel(broadcaster);

        /// create the channel
        channel.setChannel(emitter, listeners);

        emit ChannelRegistered(msg.sender, broadcaster, emitter);
    }

    /// Set the channel status on Iris contract
    /// @param broadcaster The address of the broadcaster
    /// @param emitter the address of the emitter
    /// @param active set the channel active or inactive
    function setChannelStatus(address broadcaster, address emitter, bool active) external onlySubscribed(broadcaster, msg.sender) {

        IChannel channel = IChannel(broadcaster);

        /// create the channel
        channel.setChannelStatus(emitter, active);
    }
    
    /// Set the channel lazy status on Iris contract
    /// @param broadcaster The address of the broadcaster
    /// @param emitter the address of the emitter
    /// @param lazy set the channel lazy or not
    function setChannelLazyStatus(address broadcaster, address emitter, bool lazy) external onlySubscribed(broadcaster, msg.sender) {
        
        IChannel channel = IChannel(broadcaster);

        /// create the channel
        channel.setChannelLazyStatus(emitter, lazy);
    }

    /// helpers

    /// function to check the usage left of a plan in a susbcription
    /// @param susbcriber the address of the subscriber
    /// @return available channels are left
    function checkUsageLeft(address susbcriber) public view returns (uint256) {
        Usage memory _usage = usage[susbcriber];
      
        /// return the usage left
        return _usage.total - _usage.used;
    }

    /// check network status
    /// @param networkAddress The address of the network
    /// @return bool the network status
    function getNetworkStatus(address networkAddress) public view returns (bool) {
        Network memory network = networks[networkAddress];

        return network.status;
    }

    /// get emmiters from an subscriber
    /// @param broadcaster The address of the broadcaster
    /// @param susbcriber The address of the subscriber
    /// @return address[] the emitters
    function getEmitters(address broadcaster, address susbcriber) public view returns (address[] memory) {
        RegisteredNetwork memory network = registeredNetworks[susbcriber][broadcaster];

        return network.emitters;
    }
}