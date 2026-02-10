// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title AIBlackjack - On-chain Blackjack with AI strategy hints
/// @notice A blackjack game where players wager ETH and receive basic-strategy
///         recommendations (hit, stand, double down) before each action.
/// @dev Randomness is derived from block data (NOT secure for production — use
///      Chainlink VRF or similar for real deployments). The "AI assist" is an
///      on-chain implementation of simplified basic strategy.
contract AIBlackjack {
    // -----------------------------------------------------------------------
    // Types
    // -----------------------------------------------------------------------

    enum Action { Hit, Stand, DoubleDown }
    enum Hint   { Hit, Stand, DoubleDown }
    enum GameState { None, PlayerTurn, DealerTurn, Settled }

    struct Card {
        uint8 rank;  // 1 = Ace … 13 = King
        uint8 suit;  // 0-3
    }

    struct Hand {
        Card[] cards;
        uint8 total;
        bool soft; // true when an Ace is counted as 11
    }

    struct Game {
        GameState state;
        uint256 bet;
        Hand playerHand;
        Hand dealerHand;
        uint256 nonce;
        bool doubledDown;
        uint256 payout;
    }

    // -----------------------------------------------------------------------
    // Storage
    // -----------------------------------------------------------------------

    mapping(address => Game) public games;
    mapping(address => uint256) public playerWins;
    mapping(address => uint256) public playerLosses;

    // -----------------------------------------------------------------------
    // Events
    // -----------------------------------------------------------------------

    event GameStarted(address indexed player, uint256 bet);
    event CardDealt(address indexed player, bool isPlayer, uint8 rank, uint8 suit);
    event HintGiven(address indexed player, Hint hint);
    event PlayerAction(address indexed player, Action action);
    event GameSettled(address indexed player, uint256 payout, string result);

    // -----------------------------------------------------------------------
    // Modifiers
    // -----------------------------------------------------------------------

    modifier inState(GameState _state) {
        require(games[msg.sender].state == _state, "Invalid game state");
        _;
    }

    // -----------------------------------------------------------------------
    // External — Game flow
    // -----------------------------------------------------------------------

    /// @notice Start a new blackjack hand by sending ETH as a wager.
    function startGame() external payable inState(GameState.None) {
        require(msg.value > 0, "Must wager ETH");

        Game storage g = games[msg.sender];
        g.state = GameState.PlayerTurn;
        g.bet = msg.value;
        g.nonce = 0;
        g.doubledDown = false;
        g.payout = 0;

        // Deal initial cards: player, dealer, player, dealer
        _dealCard(g, true);
        _dealCard(g, false);
        _dealCard(g, true);
        _dealCard(g, false);

        emit GameStarted(msg.sender, msg.value);

        // Check for natural blackjack (21 on first two cards)
        if (g.playerHand.total == 21) {
            _settleDealerTurn(g);
        }
    }

    /// @notice Get the AI strategy hint for the current hand.
    /// @return hint The recommended action based on basic strategy.
    function getHint() external inState(GameState.PlayerTurn) returns (Hint hint) {
        Game storage g = games[msg.sender];
        hint = _computeHint(g);
        emit HintGiven(msg.sender, hint);
    }

    /// @notice Read-only version of hint (does not emit event).
    function peekHint() external view inState(GameState.PlayerTurn) returns (Hint) {
        Game storage g = games[msg.sender];
        return _computeHint(g);
    }

    /// @notice Player chooses to hit (draw one more card).
    function hit() external inState(GameState.PlayerTurn) {
        Game storage g = games[msg.sender];
        require(!g.doubledDown, "Cannot hit after double down");

        _dealCard(g, true);
        emit PlayerAction(msg.sender, Action.Hit);

        if (g.playerHand.total > 21) {
            // Bust
            _settle(g, 0, "Player busted");
        }
    }

    /// @notice Player chooses to stand (end their turn).
    function stand() external inState(GameState.PlayerTurn) {
        Game storage g = games[msg.sender];
        emit PlayerAction(msg.sender, Action.Stand);
        _settleDealerTurn(g);
    }

    /// @notice Player doubles their bet, receives exactly one more card, then stands.
    function doubleDown() external payable inState(GameState.PlayerTurn) {
        Game storage g = games[msg.sender];
        require(g.playerHand.cards.length == 2, "Can only double on first two cards");
        require(msg.value == g.bet, "Must match original bet");

        g.bet += msg.value;
        g.doubledDown = true;

        _dealCard(g, true);
        emit PlayerAction(msg.sender, Action.DoubleDown);

        if (g.playerHand.total > 21) {
            _settle(g, 0, "Player busted after double");
        } else {
            _settleDealerTurn(g);
        }
    }

    // -----------------------------------------------------------------------
    // View helpers
    // -----------------------------------------------------------------------

    function getPlayerCards(address player) external view returns (uint8[] memory ranks, uint8[] memory suits) {
        Hand storage h = games[player].playerHand;
        uint256 len = h.cards.length;
        ranks = new uint8[](len);
        suits = new uint8[](len);
        for (uint256 i; i < len; i++) {
            ranks[i] = h.cards[i].rank;
            suits[i] = h.cards[i].suit;
        }
    }

    function getDealerCards(address player) external view returns (uint8[] memory ranks, uint8[] memory suits) {
        Hand storage h = games[player].dealerHand;
        uint256 len = h.cards.length;
        ranks = new uint8[](len);
        suits = new uint8[](len);
        for (uint256 i; i < len; i++) {
            ranks[i] = h.cards[i].rank;
            suits[i] = h.cards[i].suit;
        }
    }

    function getGameState(address player) external view returns (
        GameState state,
        uint256 bet,
        uint8 playerTotal,
        uint8 dealerTotal,
        bool playerSoft,
        bool doubledDown,
        uint256 payout
    ) {
        Game storage g = games[player];
        return (g.state, g.bet, g.playerHand.total, g.dealerHand.total, g.playerHand.soft, g.doubledDown, g.payout);
    }

    /// @notice Allows the contract to receive ETH (for funding payouts).
    receive() external payable {}

    // -----------------------------------------------------------------------
    // Internal — Card dealing
    // -----------------------------------------------------------------------

    function _dealCard(Game storage g, bool toPlayer) internal {
        uint256 rand = uint256(keccak256(abi.encodePacked(
            block.prevrandao,
            block.timestamp,
            msg.sender,
            g.nonce++
        )));

        uint8 rank = uint8((rand % 13) + 1);   // 1..13
        uint8 suit = uint8((rand >> 8) % 4);    // 0..3

        Card memory card = Card(rank, suit);

        if (toPlayer) {
            g.playerHand.cards.push(card);
            _recalcTotal(g.playerHand);
            emit CardDealt(msg.sender, true, rank, suit);
        } else {
            g.dealerHand.cards.push(card);
            _recalcTotal(g.dealerHand);
            emit CardDealt(msg.sender, false, rank, suit);
        }
    }

    function _cardValue(uint8 rank) internal pure returns (uint8) {
        if (rank >= 10) return 10;  // 10, J, Q, K
        return rank;                // A=1..9
    }

    function _recalcTotal(Hand storage hand) internal {
        uint8 total = 0;
        uint8 aces = 0;
        for (uint256 i; i < hand.cards.length; i++) {
            uint8 v = _cardValue(hand.cards[i].rank);
            total += v;
            if (hand.cards[i].rank == 1) aces++;
        }
        hand.soft = false;
        // Promote one ace from 1→11 if it doesn't bust
        if (aces > 0 && total + 10 <= 21) {
            total += 10;
            hand.soft = true;
        }
        hand.total = total;
    }

    // -----------------------------------------------------------------------
    // Internal — AI Assist (simplified basic strategy)
    // -----------------------------------------------------------------------

    /// @dev Computes a strategy hint using simplified basic strategy rules.
    ///      Considers: player total, soft/hard, dealer upcard, card count.
    function _computeHint(Game storage g) internal view returns (Hint) {
        uint8 playerTotal = g.playerHand.total;
        bool soft = g.playerHand.soft;
        uint8 dealerUp = _cardValue(g.dealerHand.cards[0].rank);
        bool canDouble = (g.playerHand.cards.length == 2 && !g.doubledDown);

        // --- Soft hands ---
        if (soft) {
            if (playerTotal >= 19) return Hint.Stand;
            if (playerTotal == 18) {
                if (dealerUp >= 9) return Hint.Hit;
                if (canDouble && dealerUp >= 3 && dealerUp <= 6) return Hint.DoubleDown;
                return Hint.Stand;
            }
            // Soft 17 or below
            if (canDouble && playerTotal >= 15 && dealerUp >= 4 && dealerUp <= 6) return Hint.DoubleDown;
            return Hint.Hit;
        }

        // --- Hard hands ---
        if (playerTotal >= 17) return Hint.Stand;

        if (playerTotal >= 13 && playerTotal <= 16) {
            if (dealerUp <= 6) return Hint.Stand;
            return Hint.Hit;
        }

        if (playerTotal == 12) {
            if (dealerUp >= 4 && dealerUp <= 6) return Hint.Stand;
            return Hint.Hit;
        }

        if (playerTotal == 11) {
            return canDouble ? Hint.DoubleDown : Hint.Hit;
        }

        if (playerTotal == 10) {
            if (canDouble && dealerUp <= 9) return Hint.DoubleDown;
            return Hint.Hit;
        }

        if (playerTotal == 9) {
            if (canDouble && dealerUp >= 3 && dealerUp <= 6) return Hint.DoubleDown;
            return Hint.Hit;
        }

        // 8 or below — always hit
        return Hint.Hit;
    }

    // -----------------------------------------------------------------------
    // Internal — Settlement
    // -----------------------------------------------------------------------

    function _settleDealerTurn(Game storage g) internal {
        g.state = GameState.DealerTurn;

        // Dealer draws until 17+
        while (g.dealerHand.total < 17) {
            _dealCard(g, false);
        }

        uint8 pTotal = g.playerHand.total;
        uint8 dTotal = g.dealerHand.total;

        if (dTotal > 21) {
            // Dealer busted
            _settle(g, g.bet * 2, "Dealer busted");
        } else if (pTotal > dTotal) {
            // Check for natural blackjack (3:2 payout)
            if (pTotal == 21 && g.playerHand.cards.length == 2) {
                _settle(g, g.bet * 5 / 2, "Blackjack!");
            } else {
                _settle(g, g.bet * 2, "Player wins");
            }
        } else if (pTotal == dTotal) {
            _settle(g, g.bet, "Push");
        } else {
            _settle(g, 0, "Dealer wins");
        }
    }

    function _settle(Game storage g, uint256 payout, string memory result) internal {
        g.state = GameState.Settled;
        g.payout = payout;

        if (payout > g.bet) {
            playerWins[msg.sender]++;
        } else if (payout < g.bet) {
            playerLosses[msg.sender]++;
        }

        emit GameSettled(msg.sender, payout, result);

        // Pay out winnings
        if (payout > 0 && address(this).balance >= payout) {
            (bool ok, ) = msg.sender.call{value: payout}("");
            require(ok, "Transfer failed");
        }

        // Reset game for next round
        _resetGame(g);
    }

    function _resetGame(Game storage g) internal {
        delete g.playerHand;
        delete g.dealerHand;
        g.state = GameState.None;
        g.bet = 0;
        g.nonce = 0;
        g.doubledDown = false;
        g.payout = 0;
    }
}
