// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PositionSplitMerge
/// @notice NFT-style position ledger with split and merge operations.
/// @dev Self-contained contract for solc 0.8.20 and newer.
contract PositionSplitMerge {
    /// @notice Human-readable collection name.
    string public constant name = "Split Merge Positions";
    /// @notice Collection symbol.
    string public constant symbol = "SMP";

    /// @notice Position data stored for each token id.
    struct Position {
        uint256 units;
        uint64 createdAt;
        bool active;
    }

    /// @notice Current administrator.
    address public admin;
    /// @notice Next token id to mint.
    uint256 public nextId = 1;
    /// @notice Maximum number of parts accepted by split.
    uint256 public maxParts = 32;
    /// @notice Maximum number of ids accepted by merge.
    uint256 public maxMergeBatch = 16;
    /// @notice When true, split and merge are disabled.
    bool public paused;

    uint256 private _totalSupply;
    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _balances;
    mapping(uint256 => Position) private _positions;
    mapping(uint256 => address) private _tokenApprovals;
    mapping(address => mapping(address => bool)) private _operatorApprovals;

    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);
    event PositionSplit(uint256 indexed sourceId, uint256 indexed firstPartId, uint256 parts, uint256 unitsPerPart, address indexed owner);
    event PositionMerged(address indexed owner, uint256 indexed mergedId, uint256 sourceCount, uint256 totalUnits);
    event LimitsChanged(uint256 maxParts, uint256 maxMergeBatch);
    event PausedChanged(bool paused);
    event AdminChanged(address indexed previousAdmin, address indexed newAdmin);

    error NotAdmin();
    error ContractPaused();
    error ZeroAddress();
    error UnknownPosition(uint256 id);
    error NotOwnerOrApproved(uint256 id);
    error InvalidParts(uint256 parts);
    error InvalidBatch(uint256 count);
    error UnitsNotDivisible(uint256 units, uint256 parts);
    error DuplicateId(uint256 id);
    error MixedOwners(uint256 expected, uint256 actual);
    error ZeroUnits();
    error BalanceUnderflow(address owner);

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin();
        _;
    }

    constructor() {
        admin = msg.sender;
        emit AdminChanged(address(0), msg.sender);
    }

    /// @notice Mint a new position with the given units.
    function mint(address to, uint256 units) external onlyAdmin returns (uint256 id) {
        if (to == address(0)) revert ZeroAddress();
        if (units == 0) revert ZeroUnits();
        id = _mint(to, units);
    }

    /// @notice Split one position into equal parts and return the new ids.
    function split(uint256 id, uint256 parts) external returns (uint256[] memory newIds) {
        if (paused) revert ContractPaused();
        if (parts < 2 || parts > maxParts) revert InvalidParts(parts);
        address owner = _requireAuthorized(id);
        Position memory source = _positions[id];
        if (!source.active) revert UnknownPosition(id);
        if (source.units % parts != 0) revert UnitsNotDivisible(source.units, parts);
        uint256 unitsPerPart = source.units / parts;
        if (unitsPerPart == 0) revert InvalidParts(parts);
        _burn(id);
        newIds = new uint256[](parts);
        for (uint256 i = 0; i < parts; i++) {
            newIds[i] = _mint(owner, unitsPerPart);
        }
        emit PositionSplit(id, newIds[0], parts, unitsPerPart, owner);
    }

    /// @notice Merge two or more positions owned by the caller into one position.
    function merge(uint256[] calldata ids) external returns (uint256 mergedId) {
        if (paused) revert ContractPaused();
        uint256 count = ids.length;
        if (count < 2 || count > maxMergeBatch) revert InvalidBatch(count);
        uint256 firstId = ids[0];
        address owner = _requireAuthorized(firstId);
        uint256 totalUnits;
        for (uint256 i = 0; i < count; i++) {
            uint256 id = ids[i];
            if (!_positions[id].active) revert UnknownPosition(id);
            if (_owners[id] != owner) revert MixedOwners(uint256(uint160(owner)), uint256(uint160(_owners[id])));
            if (!_isAuthorized(owner, msg.sender, id)) revert NotOwnerOrApproved(id);
            for (uint256 j = 0; j < i; j++) {
                if (ids[j] == id) revert DuplicateId(id);
            }
            totalUnits += _positions[id].units;
            _burn(id);
        }
        mergedId = _mint(owner, totalUnits);
        emit PositionMerged(owner, mergedId, count, totalUnits);
    }

    /// @notice Transfer a position. Approval rules follow the usual NFT pattern.
    function transferFrom(address from, address to, uint256 id) external {
        if (to == address(0)) revert ZeroAddress();
        if (_owners[id] != from) revert NotOwnerOrApproved(id);
        if (!_isAuthorized(from, msg.sender, id)) revert NotOwnerOrApproved(id);
        _transfer(from, to, id);
    }

    /// @notice Approve one address for one position.
    function approve(address approved, uint256 id) external {
        address owner = _owners[id];
        if (msg.sender != owner && !_operatorApprovals[owner][msg.sender]) revert NotOwnerOrApproved(id);
        _tokenApprovals[id] = approved;
        emit Approval(owner, approved, id);
    }

    /// @notice Set or clear an operator for all positions.
    function setApprovalForAll(address operator, bool approved) external {
        _operatorApprovals[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    /// @notice Change the split and merge bounds.
    function setLimits(uint256 newMaxParts, uint256 newMaxMergeBatch) external onlyAdmin {
        if (newMaxParts < 2 || newMaxParts > 64) revert InvalidParts(newMaxParts);
        if (newMaxMergeBatch < 2 || newMaxMergeBatch > 32) revert InvalidBatch(newMaxMergeBatch);
        maxParts = newMaxParts;
        maxMergeBatch = newMaxMergeBatch;
        emit LimitsChanged(newMaxParts, newMaxMergeBatch);
    }

    /// @notice Pause or resume split and merge operations.
    function setPaused(bool value) external onlyAdmin {
        paused = value;
        emit PausedChanged(value);
    }

    /// @notice Replace the administrator.
    function changeAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) revert ZeroAddress();
        address previous = admin;
        admin = newAdmin;
        emit AdminChanged(previous, newAdmin);
    }

    /// @notice Return the stored position fields.
    function positionOf(uint256 id) external view returns (address owner, uint256 units, uint64 createdAt, bool active) {
        owner = _owners[id];
        Position memory position = _positions[id];
        return (owner, position.units, position.createdAt, position.active);
    }

    /// @notice Return the units held by one position.
    function unitsOf(uint256 id) external view returns (uint256) {
        return _positions[id].units;
    }

    /// @notice Preview the unit size produced by a split.
    function previewSplit(uint256 id, uint256 parts) external view returns (uint256 unitsPerPart) {
        if (parts < 2 || parts > maxParts) revert InvalidParts(parts);
        uint256 units = _positions[id].units;
        if (units == 0) revert UnknownPosition(id);
        if (units % parts != 0) revert UnitsNotDivisible(units, parts);
        unitsPerPart = units / parts;
    }

    /// @notice Preview the total units and owner produced by a merge.
    function previewMerge(uint256[] calldata ids) external view returns (address owner, uint256 totalUnits) {
        uint256 count = ids.length;
        if (count < 2 || count > maxMergeBatch) revert InvalidBatch(count);
        owner = _owners[ids[0]];
        if (owner == address(0)) revert UnknownPosition(ids[0]);
        for (uint256 i = 0; i < count; i++) {
            uint256 id = ids[i];
            if (!_positions[id].active) revert UnknownPosition(id);
            if (_owners[id] != owner) revert MixedOwners(uint256(uint160(owner)), uint256(uint160(_owners[id])));
            for (uint256 j = 0; j < i; j++) {
                if (ids[j] == id) revert DuplicateId(id);
            }
            totalUnits += _positions[id].units;
        }
    }

    /// @notice Return the owner of a position.
    function ownerOf(uint256 id) public view returns (address) {
        address owner = _owners[id];
        if (owner == address(0)) revert UnknownPosition(id);
        return owner;
    }

    /// @notice Return the number of positions held by an address.
    function balanceOf(address owner) external view returns (uint256) {
        if (owner == address(0)) revert ZeroAddress();
        return _balances[owner];
    }

    /// @notice Return the total number of active positions.
    function totalSupply() external view returns (uint256) {
        return _totalSupply;
    }

    /// @notice Return the approved address for a position.
    function getApproved(uint256 id) external view returns (address) {
        return _tokenApprovals[id];
    }

    /// @notice Return whether an operator is approved for an owner.
    function isApprovedForAll(address owner, address operator) external view returns (bool) {
        return _operatorApprovals[owner][operator];
    }

    function _requireAuthorized(uint256 id) private view returns (address owner) {
        owner = _owners[id];
        if (owner == address(0)) revert UnknownPosition(id);
        if (!_isAuthorized(owner, msg.sender, id)) revert NotOwnerOrApproved(id);
    }

    function _isAuthorized(address owner, address spender, uint256 id) private view returns (bool) {
        return spender == owner || _operatorApprovals[owner][spender] || _tokenApprovals[id] == spender;
    }

    function _mint(address to, uint256 units) private returns (uint256 id) {
        if (to == address(0)) revert ZeroAddress();
        if (units == 0) revert ZeroUnits();
        id = nextId++;
        _owners[id] = to;
        _balances[to] += 1;
        _totalSupply += 1;
        _positions[id] = Position({units: units, createdAt: uint64(block.timestamp), active: true});
        emit Transfer(address(0), to, id);
    }

    function _burn(uint256 id) private {
        address owner = _owners[id];
        if (owner == address(0)) revert UnknownPosition(id);
        if (_balances[owner] == 0) revert BalanceUnderflow(owner);
        _balances[owner] -= 1;
        _totalSupply -= 1;
        delete _owners[id];
        delete _positions[id];
        delete _tokenApprovals[id];
        emit Transfer(owner, address(0), id);
    }

    function _transfer(address from, address to, uint256 id) private {
        if (_balances[from] == 0) revert BalanceUnderflow(from);
        _balances[from] -= 1;
        _balances[to] += 1;
        _owners[id] = to;
        delete _tokenApprovals[id];
        emit Transfer(from, to, id);
    }
}
