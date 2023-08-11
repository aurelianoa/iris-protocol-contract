// SPDX-License-Identifier: MIT

/*
'####:'########::'####::'######::                   
. ##:: ##.... ##:. ##::'##... ##:                   
: ##:: ##:::: ##:: ##:: ##:::..::                   
: ##:: ########::: ##::. ######::                   
: ##:: ##.. ##:::: ##:::..... ##:                   
: ##:: ##::. ##::: ##::'##::: ##:                   
'####: ##:::. ##:'####:. ######::                   
....::..:::::..::....:::......:::                   
'########::'########::'########::'######::'##:::::::
 ##.... ##: ##.... ##:... ##..::'##... ##: ##:::::::
 ##:::: ##: ##:::: ##:::: ##:::: ##:::..:: ##:::::::
 ########:: ########::::: ##:::: ##::::::: ##:::::::
 ##.....::: ##.. ##:::::: ##:::: ##::::::: ##:::::::
 ##:::::::: ##::. ##::::: ##:::: ##::: ##: ##:::::::
 ##:::::::: ##:::. ##:::: ##::::. ######:: ########:
..:::::::::..:::::..:::::..::::::......:::........:: 
 */

/// @title Iris Protocol
/// @notice Iris is a protocol that allows you to create a channel between two contracts
/// @author aurelianoa.eth | @aurealarcon | Copilot (Github) `Thanks bro`
/// @dev This contract is the main contract of the Iris protocol

pragma solidity ^0.8.17;
import { Listener } from "@aurelianoa/iris-channels/contracts/listener/Listener.sol";
import { IListener } from "@aurelianoa/iris-channels/contracts/listener/IListener.sol";
import { IChannel } from "@aurelianoa/iris-channels/contracts/channel/IChannel.sol";
import { INetwork } from "@aurelianoa/iris-channels/contracts/network/INetwork.sol";

import { ArrayManager } from "./Helpers/ArrayManager.sol";
import { Authorized } from "@privylabs/authorized/contracts/Authorized.sol";

contract Iris is INetwork, Authorized, ArrayManager {

    struct ChannelStruct {
        address[] listeners;
        bool active;
        bool lazy;
    }

    /// Storage
    
    mapping (address => ChannelStruct) private channels;

    /// Events

    event ListenLog(address indexed channel, address indexed listener, string indexed eventIndex, bytes data, bool status, bytes errorReason);
    event EventLog(address indexed channel, string indexed eventIndex, bytes data);
    event ChannelNotActiveLog(address indexed channel);

    /// Errors

    error NoIListener(address listener);
    error NoIChannel(address _channel);
    error ChannelNotActive();
    error ListenerAlreadyAdded();
    error ListenerNotFound();

    /// Modifiers

    modifier listenerSupport(address listener) {
        if(!isIListener(listener)) revert NoIListener(listener);
        
        _;
    }

    modifier channelSupport(address _channel) {
        if(!isIChannel(_channel)) revert NoIChannel(_channel);

        _;
    }
    
    modifier channelActive(address _channel) {
        /// @notice: the channel sender (emitter) does not revert when the channel is close (active = false).
        /// This is to prevent the channel sender not be able to complete an operation if the channel is closed.
        if(channels[_channel].active) {
            _;
        } else {
            emit ChannelNotActiveLog(_channel);
        }
    }

    /// Check if the contract supports the IListener interface
    /// @param listener The address of the listener contract
    /// @return true if the contract supports the IListener interface
    function isIListener(address listener) internal view returns (bool) {
        IListener listenerContract = IListener(listener);
        return listenerContract.supportsIListenerInterface(type(IListener).interfaceId);
    }

    /// Check if the contract supports the IChannel interface
    /// @param _channel The address of the channel contract
    /// @return true if the contract supports the IChannel interface
    function isIChannel(address _channel) internal view returns (bool) {
        IChannel channelContract = IChannel(_channel);
        return channelContract.supportsIChannelInterface(type(IChannel).interfaceId);
    }

    /// internal function to add listeners to a channel
    /// @param _channel the channel contract address
    /// @param listeners the listeners contract addresses
    function addListeners(address _channel, address[] memory listeners) internal {
        uint256 i = 0;
        while(i < listeners.length) {
            address _listener = listeners[i];
            
            if(!isIListener(_listener)) revert NoIListener(_listener);

            bool found = isInArray(channels[_channel].listeners, _listener);
            if(!found) {
                channels[_channel].listeners.push(_listener);
            }
            unchecked { ++i; }
        }
    }

    /// Set Channel Status
    /// @param _channel the _channel contract address
    /// @param active the channel status
    function setChannelStatus(address _channel, bool active) external channelSupport(_channel) onlyAuthorizedOperator {
       
        channels[_channel].active = active;
    }

    /// Set Channel Lazy Status
    /// @param _channel the emmiter contract address
    /// @param lazy the channel lazy status
    function setChannelLazyStatus(address _channel, bool lazy) external channelSupport(_channel) onlyAuthorizedOperator {
       
        channels[_channel].lazy = lazy;
    }
    
    /// Set Channel Listener
    /// @param _channel the channel contract address
    /// @param listener the listener contract address
    function addChannelListener(address _channel, address listener) external listenerSupport(listener) onlyAuthorizedOperator {     
        bool found = isInArray(channels[_channel].listeners, listener);
        if(found) revert ListenerAlreadyAdded();
        channels[_channel].listeners.push(listener);
    }

    /// Add Channel Listeners
    /// @param _channel the channel contract address
    /// @param listeners the listeners contract addresses
    function addChannelListeners(address _channel, address[] memory listeners) external onlyAuthorizedOperator {
        addListeners(_channel, listeners);
    }

    /// Remove channel listener
    /// @param _channel the channel contract address
    /// @param listener the listener contract address
    function removeChannelListener(address _channel, address listener) external onlyAuthorizedOperator {
        address[] memory _listeners = channels[_channel].listeners;
        uint256 index = findInArray(_listeners, listener);
        
        if(index > _listeners.length) revert ListenerNotFound();

        removeFromArray(channels[_channel].listeners, index);
    }

    /// Set channel info
    /// @param _channel the channel contract address
    /// @param listeners the listeners contract addresses
    function setChannel(address _channel, address[] memory listeners) external channelSupport(_channel) onlyAuthorizedOperator {
        /// @notice it does accept register a channel with no listeners, for convience
        addListeners(_channel, listeners);

        /// @dev initial status, Channel will be closed for security reasons
        channels[_channel].active = false;
        channels[_channel].lazy = false;
    }
    
    /// Broadcast a Message
    /// @param eventIndex the event index
    /// @param data the data to be broadcasted
    /// @dev the data object could be an empty string
    function broadcast(string memory eventIndex, bytes memory data) external channelActive(msg.sender) {
        uint256 i = 0;
        ChannelStruct memory channel = channels[msg.sender];
        bytes memory errorReason = "";
        while(i < channels[msg.sender].listeners.length) {
            bool status = false;
            address _listener = channel.listeners[i];
            if(channels[msg.sender].lazy) {          
                try IListener(_listener).listen(msg.sender, eventIndex, data) {
                    status = true;
                } catch(bytes memory reason) {
                    status = false;
                    errorReason = reason;
                }
            } else {
                IListener(_listener).listen(msg.sender, eventIndex, data);
                status = true;     
            }

            unchecked { ++i; }
            emit ListenLog(msg.sender, _listener, eventIndex, data, status, errorReason);
        }
        emit EventLog(msg.sender, eventIndex, data);
    }
    
    /// Get Channel listeners
    /// @param _channel the channel contract address
    /// @return array listeners contract addresses
    function getListeners(address _channel) public view returns (address[] memory) {
        return channels[_channel].listeners;
    }

    /// Get Channel Status
    /// @param _channel the channel contract address
    /// @return true if the channel is active
    function getChannelStatus(address _channel) public view returns (bool) {
        return channels[_channel].active;
    }

    /// Get Channel Lazy Status
    /// @param _channel the channel contract address
    /// @return true if the channel is lazy
    function getChannelLazyStatus(address _channel) public view returns (bool) {
        return channels[_channel].lazy;
    }
}