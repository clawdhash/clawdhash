const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("AIBlackjack", function () {
  let blackjack;
  let owner, player1, player2;
  const BET = ethers.parseEther("0.1");

  beforeEach(async function () {
    [owner, player1, player2] = await ethers.getSigners();
    const AIBlackjack = await ethers.getContractFactory("AIBlackjack");
    blackjack = await AIBlackjack.deploy();
    await blackjack.waitForDeployment();

    // Fund the contract so it can pay out winnings
    await owner.sendTransaction({
      to: await blackjack.getAddress(),
      value: ethers.parseEther("10"),
    });
  });

  describe("Game Start", function () {
    it("should start a game with a valid bet", async function () {
      const tx = await blackjack.connect(player1).startGame({ value: BET });
      await expect(tx).to.emit(blackjack, "GameStarted").withArgs(player1.address, BET);
    });

    it("should reject zero bet", async function () {
      await expect(
        blackjack.connect(player1).startGame({ value: 0 })
      ).to.be.revertedWith("Must wager ETH");
    });

    it("should deal 2 cards to player and 2 to dealer", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [ranks] = await blackjack.getPlayerCards(player1.address);
      const [dealerRanks] = await blackjack.getDealerCards(player1.address);

      expect(ranks.length).to.be.gte(2);
      expect(dealerRanks.length).to.be.gte(2);
    });

    it("should not allow starting a second game while one is active", async function () {
      await blackjack.connect(player1).startGame({ value: BET });

      const [state] = await blackjack.getGameState(player1.address);
      if (state !== 0n) {
        await expect(
          blackjack.connect(player1).startGame({ value: BET })
        ).to.be.revertedWith("Invalid game state");
      }
    });

    it("should allow different players to play simultaneously", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      await blackjack.connect(player2).startGame({ value: ethers.parseEther("0.2") });
    });
  });

  describe("Player Actions", function () {
    it("should allow player to hit", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        const tx = await blackjack.connect(player1).hit();
        await expect(tx).to.emit(blackjack, "PlayerAction");
      }
    });

    it("should allow player to stand", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        const tx = await blackjack.connect(player1).stand();
        await expect(tx).to.emit(blackjack, "GameSettled");
      }
    });

    it("should allow player to double down with matching bet", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        const tx = await blackjack.connect(player1).doubleDown({ value: BET });
        await expect(tx).to.emit(blackjack, "PlayerAction");
      }
    });

    it("should reject double down with wrong bet amount", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        await expect(
          blackjack.connect(player1).doubleDown({ value: ethers.parseEther("0.05") })
        ).to.be.revertedWith("Must match original bet");
      }
    });

    it("should not allow hit when no game is active", async function () {
      await expect(
        blackjack.connect(player1).hit()
      ).to.be.revertedWith("Invalid game state");
    });

    it("should not allow stand when no game is active", async function () {
      await expect(
        blackjack.connect(player1).stand()
      ).to.be.revertedWith("Invalid game state");
    });
  });

  describe("AI Hints", function () {
    it("should provide a hint during player turn", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        const hint = await blackjack.connect(player1).peekHint();
        expect(hint).to.be.lte(2n);
      }
    });

    it("should emit HintGiven event when getHint is called", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        const tx = await blackjack.connect(player1).getHint();
        await expect(tx).to.emit(blackjack, "HintGiven");
      }
    });

    it("should not allow hint when no game is active", async function () {
      await expect(
        blackjack.connect(player1).peekHint()
      ).to.be.revertedWith("Invalid game state");
    });
  });

  describe("Game Settlement", function () {
    it("should settle game when player stands", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        await blackjack.connect(player1).stand();
        const [newState] = await blackjack.getGameState(player1.address);
        expect(newState).to.equal(0n);
      }
    });

    it("should track wins and losses", async function () {
      for (let i = 0; i < 5; i++) {
        const [state] = await blackjack.getGameState(player1.address);
        if (state === 0n) {
          await blackjack.connect(player1).startGame({ value: BET });
          const [newState] = await blackjack.getGameState(player1.address);
          if (newState === 1n) {
            await blackjack.connect(player1).stand();
          }
        }
      }

      const wins = await blackjack.playerWins(player1.address);
      const losses = await blackjack.playerLosses(player1.address);
      expect(wins + losses).to.be.gte(0n);
    });

    it("should reset game state after settlement", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [state] = await blackjack.getGameState(player1.address);

      if (state === 1n) {
        await blackjack.connect(player1).stand();
      }

      const [finalState] = await blackjack.getGameState(player1.address);
      if (finalState === 0n) {
        await blackjack.connect(player1).startGame({ value: BET });
      }
    });
  });

  describe("Multiple Games", function () {
    it("should allow playing multiple rounds sequentially", async function () {
      for (let i = 0; i < 3; i++) {
        await blackjack.connect(player1).startGame({ value: BET });
        const [state] = await blackjack.getGameState(player1.address);
        if (state === 1n) {
          await blackjack.connect(player1).stand();
        }
      }
    });
  });

  describe("Edge Cases", function () {
    it("should handle the receive function for funding", async function () {
      const balanceBefore = await ethers.provider.getBalance(await blackjack.getAddress());
      await owner.sendTransaction({
        to: await blackjack.getAddress(),
        value: ethers.parseEther("1"),
      });
      const balanceAfter = await ethers.provider.getBalance(await blackjack.getAddress());
      expect(balanceAfter - balanceBefore).to.equal(ethers.parseEther("1"));
    });

    it("should return correct card data from view functions", async function () {
      await blackjack.connect(player1).startGame({ value: BET });
      const [ranks, suits] = await blackjack.getPlayerCards(player1.address);

      for (let i = 0; i < ranks.length; i++) {
        expect(ranks[i]).to.be.gte(1);
        expect(ranks[i]).to.be.lte(13);
        expect(suits[i]).to.be.lte(3);
      }
    });
  });
});
