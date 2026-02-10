require("@nomicfoundation/hardhat-toolbox");
const { subtask } = require("hardhat/config");
const path = require("path");

// Use the local solcjs compiler (avoids downloading from the internet)
subtask("compile:solidity:solc:get-build", async (args) => {
  const solcJsPath = path.join(__dirname, "node_modules", "solc", "soljson.js");
  return {
    version: args.solcVersion,
    longVersion: args.solcVersion,
    compilerPath: solcJsPath,
    isSolcJs: true,
  };
});

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: "0.8.26",
};
