// SPDX-License-Identifier: UNLICENSED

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
        string planId;
        Plan plan;
        uint256 usage;
        bool active;
    }

    /// mapping of plan id and plan
    mapping(string => Plan) public plans;

    /// mapping of wallet address to plan
    mapping(address => mapping (string => Subscription)) public subscriptions;

    /// Errors
    error PlanDoesNotExist();
    error PlanNotActive();
    error SubscriptionNotActive();
    error SubscriptionExpired();
    error AlreadySubscribedToCurrentActivePlan();

    /// modifiers
    modifier planExists(string memory planId) {
        if(!plans[planId].active) revert PlanDoesNotExist();

        _;
    }

    modifier onlyActiveSubscription(string memory planId, address susbcriber) {
        if(!subscriptions[susbcriber][planId].active) revert SubscriptionNotActive();
        if(checkUsageLeft(planId, susbcriber) <= 0) revert SubscriptionExpired();

        _;
    }

    modifier onlySubscribed(string memory planId, address susbcriber) {
        if(!subscriptions[susbcriber][planId].active) revert SubscriptionNotActive();

        _;
    }

    modifier updateSubscriptionUsage(string memory planId, address susbcriber) {
        _;
        subscriptions[susbcriber][planId].usage += 1;
    }

    /// Admin functions

    /// function to create a new plan
    /// @param planId The id of the plan
    /// @param price The price of the plan
    /// @param channel The address of the channel
    /// @param channelsQty The number of channels of the plan
    function createPlan(string memory planId, uint256 price, address channel, uint256 channelsQty) external onlyOwnerOrAuthorizedAdmin {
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
    function updatePlanPrice(string memory planId, uint256 price) external onlyOwnerOrAuthorizedAdmin {
        Plan memory plan = plans[planId];
        /// update the plan object
        plan.price = price;
        setPlan(planId, plan);
    }

    /// external function to update a plan's channels quantity
    /// @param planId The id of the plan
    /// @param channelsQty The new channels quantity of the plan
    function updatePlanChannelsQty(string memory planId, uint256 channelsQty) external onlyOwnerOrAuthorizedAdmin {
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
    /// @param planId The id of the plan
    /// @param susbcriber the address of the subscriber
    /// @return available channels are left
    function checkUsageLeft(string memory planId, address susbcriber) public view returns (uint256) {
        Subscription memory subscription = subscriptions[susbcriber][planId];
        /// reutrn 0 if the subscription is not active or doesn not exist
        if(!subscription.active) return 0;
        /// return the usage left
        return subscription.plan.channelsQty - subscription.usage;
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
        
        /// check that the user is not already subscribed to the current active plan
        if(subscriptions[msg.sender][planId].active) revert AlreadySubscribedToCurrentActivePlan();
        /// check if there's usage left
        if(checkUsageLeft(planId, msg.sender) > 0) revert AlreadySubscribedToCurrentActivePlan();
        /// check that the plan's price is equal to the amount sent
        require(plan.price == msg.value, "PaymentGateway: The amount sent is not equal to the plan's price");
        
        //create the susbcription object 
        Subscription memory subscription = Subscription(planId, plan, 0, true);

        subscriptions[msg.sender][planId] = subscription;
    }

    /// external function to unsubscribe a wallet from a plan
    /// @param planId The id of the plan
    function unsubscribe(string memory planId) external {
        /// get the plan by planId
        Plan memory plan = plans[planId];
        /// check that the plan exists
        if(plan.price == 0) revert PlanDoesNotExist();
        /// check that the plan is active
        if(!plan.active) revert PlanNotActive();
        /// check that the subscription is already inactive
        if(!subscriptions[msg.sender][planId].active) revert SubscriptionNotActive();
        
        /// cancel the subscription
        subscriptions[msg.sender][planId].active = false;
    }

    /// function to reactivate a subscription
    /// @param planId The id of the plan
    function reactivateSubscription(string memory planId) external {
        /// get the plan by planId
        Plan memory plan = plans[planId];
        /// check that the plan exists
        if(plan.price == 0) revert PlanDoesNotExist();
        /// check that the subscription is already active
        if(keccak256(abi.encodePacked((subscriptions[msg.sender][planId].planId))) != keccak256(abi.encodePacked((planId)))) revert SubscriptionNotActive();

        /// reactivate the subscription
        subscriptions[msg.sender][planId].active = true;
    }

    /// Create a channel on Iris contract
    /// @param planId The id of the plan
    /// @param emitter The address of the emitter
    /// @param listeners The addresses of the listeners
    function createChannel(string memory planId, address emitter, address[] memory listeners) onlyActiveSubscription(planId, msg.sender) updateSubscriptionUsage(planId, msg.sender) external {
        /// get the plan by planId
        Plan memory plan = subscriptions[msg.sender][planId].plan;
        /// check that the user is subscribed to the current active plan
        if(!plan.active) revert AlreadySubscribedToCurrentActivePlan();
        /// check if there's usage left
        if(checkUsageLeft(planId, msg.sender) <= 0) revert SubscriptionExpired();

        IChannel channel = IChannel(plan.channel);

        /// create the channel
        channel.setChannel(emitter, listeners);
    }

    /// Set the channel status on Iris contract
    /// @param planId the id of the plan
    /// @param emitter the address of the emitter
    /// @param active set the channel active or inactive
    function setChannelStatus(string memory planId, address emitter, bool active) external onlySubscribed(planId, msg.sender) {
        /// get the plan by planId
        Plan memory plan = plans[planId];
        /// check that the plan exists
        if(plan.price == 0) revert PlanDoesNotExist();
        /// check that the plan is active
        if(!plan.active) revert PlanNotActive();
        /// check that the user is subscribed to the current active plan
        if(!subscriptions[msg.sender][planId].active) revert AlreadySubscribedToCurrentActivePlan();
        /// check if there's usage left
        if(checkUsageLeft(planId, msg.sender) <= 0) revert SubscriptionExpired();

        IChannel channel = IChannel(plan.channel);

        /// create the channel
        channel.setChannelStatus(emitter, active);
    }
    
    /// Set the channel lazy status on Iris contract
    /// @param planId the id of the plan
    /// @param emitter the address of the emitter
    /// @param lazy set the channel lazy or not
    function setChannelLazyStatus(string memory planId, address emitter, bool lazy) external onlySubscribed(planId, msg.sender) {
        /// get the plan by planId
        Plan memory plan = plans[planId];
        /// check that the plan exists
        if(plan.price == 0) revert PlanDoesNotExist();
        /// check that the plan is active
        if(!plan.active) revert PlanNotActive();
        /// check that the user is subscribed to the current active plan
        if(!subscriptions[msg.sender][planId].active) revert AlreadySubscribedToCurrentActivePlan();
        /// check if there's usage left
        if(checkUsageLeft(planId, msg.sender) <= 0) revert SubscriptionExpired();

        IChannel channel = IChannel(plan.channel);

        /// create the channel
        channel.setChannelLazyStatus(emitter, lazy);
    }

}