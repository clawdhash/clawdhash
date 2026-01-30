// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title Counter
/// @notice A simple counter contract for demonstration purposes
contract Counter {
    uint256 public number;

    /// @notice Sets the counter to a new value
    /// @param newNumber The value to set the counter to
    function setNumber(uint256 newNumber) public {
        number = newNumber;
    }

    /// @notice Increments the counter by 1
    function increment() public {
        number++;
    }
}
