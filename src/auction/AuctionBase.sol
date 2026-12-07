// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title AuctionBase (version provisoire - partie de Zeineb Chehidi)
/// @dev Contrat NEUTRE : ni faille, ni protection. Flux d'enchere commun.
abstract contract AuctionBase {
    struct Auction {
        address seller;
        string description;
        uint256 reservePrice;
        uint256 endTime;
        address highestBidder;
        uint256 highestBid;
        bool ended;
        bool cancelled;
    }

    mapping(uint256 => Auction) public auctions;
    uint256 public nextAuctionId;

    event AuctionCreated(
        uint256 indexed id, address indexed seller, string description, uint256 reservePrice, uint256 endTime
    );
    event BidPlaced(uint256 indexed id, address indexed bidder, uint256 amount);
    event AuctionEnded(uint256 indexed id, address winner, uint256 amount);
    event AuctionCancelled(uint256 indexed id);
    event Withdrawn(address indexed to, uint256 amount);

    function createAuction(string calldata description, uint256 reservePrice, uint256 duration)
        public
        virtual
        returns (uint256 id)
    {
        require(duration > 0, "Duree nulle");
        id = nextAuctionId++;
        uint256 endTime = block.timestamp + duration;
        auctions[id] = Auction(msg.sender, description, reservePrice, endTime, address(0), 0, false, false);
        emit AuctionCreated(id, msg.sender, description, reservePrice, endTime);
    }

    function bid(uint256 id) public payable virtual {
        Auction storage a = auctions[id];
        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp < a.endTime, "Enchere expiree");
        require(msg.value > a.highestBid, "Offre trop basse");

        address previousBidder = a.highestBidder;
        uint256 previousBid = a.highestBid;

        a.highestBidder = msg.sender;
        a.highestBid = msg.value;

        if (previousBidder != address(0)) {
            _refundPreviousBidder(previousBidder, previousBid);
        }
        emit BidPlaced(id, msg.sender, msg.value);
    }

    function endAuction(uint256 id) public virtual;
    function cancelAuction(uint256 id) public virtual;
    function _refundPreviousBidder(address bidder, uint256 amount) internal virtual;
}
