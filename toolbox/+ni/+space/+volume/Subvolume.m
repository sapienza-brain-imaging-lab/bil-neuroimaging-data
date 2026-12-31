classdef (HandleCompatible) Subvolume < ni.space.volume.Volume
	properties (GetAccess = public, SetAccess = private)
		voxelList
	end
	
	methods (Access = public)
		function this = Subvolume (volume, voxelList)
			arguments
				volume(1,1)			ni.space.volume.Volume
				voxelList(1,:)		double {mustBeInteger, mustBePositive, mustBeNonempty}
			end
			
			this = this@ni.space.volume.Volume(volume.numVoxels);
			this.numNodes = length(voxelList);
			this.voxelList = voxelList;
			this.dataSpace = volume.dataSpace;
			this.matrix = volume.matrix;
		end
		
		function that = volume (this)
			that = ni.space.volume.Volume.empty;
			for i=1:numel(this)
				that(i) = ni.space.volume.Volume(this(i).numVoxels);
				that(i).dataSpace = this(i).dataSpace;
				that(i).matrix = this(i).matrix;
			end
		end
		
		function that = crop (this)
			%CROP           Crop subvolume
			%
			%  Y = CROP(X) creates a subvolume Y from subvolume X which
			%  is as small as possible to contain all voxels whose indices
			%  are in subvolume X.

			arguments
				this(1,1)		ni.space.volume.Volume
			end

			[V, idx] = crop(volume(this), this.voxelList);
			that = subvolume(V, idx);
		end
	end
	
	methods (Access = protected)
		function x = getComparable (this)
			x = getComparable@ni.space.volume.Volume(this);
			x(:,end) = cellfun(@sum, {this.voxelList})';
		end

		function that = joinObjects (this)
			% Combine multiple sub-volumes into one
			if (numel(this) < 2)
				that = this;
				return
			end
			this = this(:);

			mat = reshape(cat(3, this.matrix), 16, [])';

		end

		function mm = computeLocation (this, idx)
			mm = computeLocation@ni.space.volume.Volume(this, this.voxelList(idx));
		end

		function edge = computeEdges (this, idx)
			if isempty(idx)
				idx = 1:this.numNodes;
			end
			
			dst		= neighborIndex(this, this.voxelList(idx));
			src		= repmat(idx, size(dst,1), 1);
			[ex,dst]= ismember(dst, this.voxelList);
			edge	= [src(ex), dst(ex)];

			[~,j]		= min(edge, [], 2);
			edge(j==2,:)= edge(j==2, [2,1]);
			edge		= unique(edge, 'rows');
		end
		
		function flag = isConnected (this, edge)
			flag = isConnected@ni.space.volume.Volume(this, this.voxelList(edge));
		end
		
		function neigh = computeNeighborMatrix (this, idx)
			if isempty(idx)
				idx = 1:this.numNodes;
			end
			
			dst		= neighborIndex(this, this.voxelList(idx));
			src		= repmat(1:length(idx), size(dst,1), 1);
			[ex,dst]= ismember(dst, this.voxelList(idx));
			edge	= [src(ex), dst(ex)];
			neigh	= logical(sparse(edge(:,1), edge(:,2), 1, length(idx), length(idx)));
		end
		
		function mask = erodeMask (this, mask)
			mask = erodeByNeighbors(this, mask);
		end
		
		function mask = dilateMask (this, mask)
			mask = dilateByNeighbors(this, mask);
		end
		
		function clu = clusterizeMask (this, mask)
			clu = clusterizeByNeighbors(this, mask);
		end
		
		function peak = findPeaks (this, data, mask)
			peak = peaksByNeighbors(this, data, mask);
		end
		
		function [bas, peak] = computeWatershed (this, data, mask, peak)
			[bas, peak] = watershedByNeighbors(this, data, mask, peak);
		end
		
		function b = computeBorders (this, data)
			voldata = zeros(this.numVoxels);
			voldata(this.voxelList) = double(data(:));
			b = computeBorders@ni.space.volume.Volume(this, voldata);
			b = b(this.voxelList);
		end
		
		function y = smoothData (this, data, mask, fwhm, arg)
			n  = size(data,1);

			voldata = NaN(n, prod(this.numVoxels));
			voldata(:, this.voxelList) = data;

			volmask = false(1, prod(this.numVoxels));
			volmask(this.voxelList) = mask;

			y = smoothData@ni.space.volume.Volume(this, voldata, volmask, fwhm, arg);
			y = y(:, this.voxelList);
		end
	
		function data = preprocessMultipleDataArray (this, data)
			assert(ismatrix(data), "Invalid data dimensions.");
			if size(data,2) == prod(this.numVoxels)
				expandedFormat(true);
				data = data(:, this.voxelList);
			else
				assert(size(data,2) == this.numNodes, "Invalid data dimensions.");
				expandedFormat(false);
			end
		end
		
		function [data, peak] = preprocessDataArray (this, data, peak)
			% A row with one value for each node is never expanded, even if
			% the nodes are all the voxels of the volume
			if numel(data) == prod(this.numVoxels) && ~isequal(size(data), [1, this.numNodes])
				expandedFormat(true);
				data = data(this.voxelList);
				if nargin < 3 || isempty(peak)
					peak = [];
				else
					mustBeLessThanOrEqual(peak, prod(this.numVoxels));
					[ex, peak] = ismember(peak, this.voxelList);
					peak = peak(ex);
				end
			else
				if nargin < 3 || isempty(peak)
					peak = [];
				end
				[data, peak] = preprocessDataArray@ni.space.volume.Volume(this, data, peak);
				expandedFormat(false);
			end
		end
		
		function data = postprocessMultipleDataArray (this, data)
			if expandedFormat()
				out = zeros([size(data,1), prod(this.numVoxels)], class(data));
				out(:, this.voxelList) = data;
				data = out;
			end
		end
		
		function data = postprocessDataArray (this, data)
			if expandedFormat()
				out = zeros(this.numVoxels, class(data));
				out(this.voxelList) = data;
				data = out;
			end
		end
		
		function index = postprocessIndexArray (this, index)
			if expandedFormat()
				index = this.voxelList(index);
			end
		end
	end
end

function out = expandedFormat (in)
	persistent format
	if nargin
		format = in;
	else
		out = format;
	end
end
