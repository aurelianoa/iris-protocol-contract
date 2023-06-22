// SPDX-License-Identifier: MIT

/*
    Gateway Contract
*/
/// @title Gateway Contract
/// @author @aurealarcon aurelianoa.eth
/// @notice The contract responsible to manage subscriptions


pragma solidity ^0.8.17;

import { Authorized } from "@privylabs/authorized/contracts/Authorized.sol";
import { IChannel } from "@aurelianoa/iris-channels/contracts/channel/IChannel.sol";

contract Gateway is Authorized {

    /// struct to store plan's info
    struct Plan {
        uint256 price;
        address channel;
        uint256 channelsQty;
        bool active; 
    }

    struct Subscription {
        address channel;
    }

    struct Usage {
        uint256 used;
        uint256 total;
    }

    /// mapping of plan id and plan
    mapping(string => Plan) public plans;

    /// mapping of wallet address to plan
    mapping(address => Subscription) public subscriptions;

    /// mapping of wallet address and usage
    mapping(address => Usage) public usage;

    /// Errors
    error PlanDoesNotExist();
    error PlanNotActive();
    error SubscriptionNotActive();
    error SubscriptionExpired();
    error AlreadySubscribedToCurrentActivePlan();
    error NotUsageLeft();

    /// modifiers
    modifier planExists(string memory planId) {
        if(!plans[planId].active) revert PlanDoesNotExist();

        _;
    }

    modifier onlyActiveSubscription(address susbcriber) {
        if(checkUsageLeft(susbcriber) <= 0) revert NotUsageLeft();

        _;
    }

    modifier onlySubscribed(address susbcriber) {
        if(usage[susbcriber].total <= 0) revert SubscriptionNotActive();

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
    /// @param channel The address of the channel
    /// @param channelsQty The number of channels of the plan
    function createPlan(string memory planId, uint256 price, address channel, uint256 channelsQty) external onlyAuthorizedAdmin {
        plans[planId] = Plan(price, channel, channelsQty, true);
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
    /// @param channelsQty The new channels quantity of the plan
    function updatePlanChannelsQty(string memory planId, uint256 channelsQty) external onlyAuthorizedAdmin {
        Plan memory plan = plans[planId];
        /// update the plan object
        plan.channelsQty = channelsQty;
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

    /// function to check the usage left of a plan in a susbcription
    /// @param susbcriber the address of the subscriber
    /// @return available channels are left
    function checkUsageLeft(address susbcriber) public view returns (uint256) {
        Usage memory _usage = usage[susbcriber];
      
        /// return the usage left
        return _usage.total - _usage.used;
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
        require(plan.price == msg.value, "PaymentGateway: The amount sent is not equal to the plan's price");
        
        /// create the susbcription object 
        Subscription memory subscription = Subscription(plan.channel);

        subscriptions[msg.sender] = subscription;

        /// increase the usage of the subscriber
        Usage storage _usage = usage[msg.sender];

        _usage.total += plan.channelsQty;
        
    }

    /// TODO: Rework the unsubscribe option

    /// Create a channel on Iris contract
    /// @param emitter The address of the emitter
    /// @param listeners The addresses of the listeners
    function createChannel(address emitter, address[] memory listeners) onlyActiveSubscription(msg.sender) updateSubscriptionUsage(msg.sender) external {
        /// get the plan by planId
        address channelAddress = subscriptions[msg.sender].channel;
   
        IChannel channel = IChannel(channelAddress);

        /// create the channel
        channel.setChannel(emitter, listeners);
    }

    /// Set the channel status on Iris contract
    /// @param emitter the address of the emitter
    /// @param active set the channel active or inactive
    function setChannelStatus(address emitter, bool active) external onlySubscribed(msg.sender) {
    
        address channelAddress = subscriptions[msg.sender].channel;
    
        IChannel channel = IChannel(channelAddress);

        /// create the channel
        channel.setChannelStatus(emitter, active);
    }
    
    /// Set the channel lazy status on Iris contract
    /// @param emitter the address of the emitter
    /// @param lazy set the channel lazy or not
    function setChannelLazyStatus(address emitter, bool lazy) external onlySubscribed(msg.sender) {
        
        address channelAddress = subscriptions[msg.sender].channel;
    
        IChannel channel = IChannel(channelAddress);

        /// create the channel
        channel.setChannelLazyStatus(emitter, lazy);
    }

}