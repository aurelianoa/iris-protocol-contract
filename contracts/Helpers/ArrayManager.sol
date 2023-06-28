// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

abstract contract ArrayManager {
    /// Find in array
    /// @param addresses the array of addresses
    /// @param lookUp the address to look up
    /// @return the index of the address in the array
    function findInArray(address[] memory addresses, address lookUp) internal pure returns(uint256) {
        uint256 i = 0;
        
        uint256 found_index = addresses.length; /// @notice set up out of bounds

        while (i < addresses.length) {
            if(addresses[i] == lookUp) {
                found_index = i;
                break;
            }
            unchecked { ++i; }
        }

        return found_index;
    }

    /// Is in Array
    /// @param addresses the array of addresses
    /// @param lookUp the address to look up
    /// @return true if the address is in the array
    function isInArray(address[] memory addresses, address lookUp) internal pure returns (bool) {
        return findInArray(addresses, lookUp) < addresses.length;
    }

    /// Remove from array
    /// @param addresses the array of addresses
    /// @param index the index of the address to be removed
    function removeFromArray(address[] storage addresses, uint256 index) internal {
        if(index > addresses.length) return;

        addresses[index] = addresses[addresses.length - 1];
        addresses.pop();
    }
}