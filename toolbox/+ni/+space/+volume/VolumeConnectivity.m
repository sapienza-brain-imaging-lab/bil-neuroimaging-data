classdef VolumeConnectivity
	enumeration
		Edges2d		(2, 1)
		Corners2d	(2, 2)
		Faces3d		(3, 1)
		Edges3d		(3, 2)
		Corners3d	(3, 3)
	end

	properties
		dims
		connectivity
		offset
	end

	methods (Static)
		function [varargout] = default2d (type)
			arguments
				type(1,1)	ni.space.volume.VolumeConnectivity = ni.space.volume.VolumeConnectivity.Corners2d
			end

			persistent connectivityType
			if nargin
				assert(type.dims == 2, 'Invalid connectivity type %s: must be 2d.', type);
				connectivityType = type;
				varargout = {};
			else
				if isempty(connectivityType)
					connectivityType = type;
				end
				varargout = {connectivityType};
			end
		end

		function [varargout] = default3d (type)
			arguments
				type(1,1)	ni.space.volume.VolumeConnectivity = ni.space.volume.VolumeConnectivity.Edges3d
			end

			persistent connectivityType
			if nargin
				assert(type.dims == 3, 'Invalid connectivity type %s: must be 3d.', type);
				connectivityType = type;
				varargout = {};
			else
				if isempty(connectivityType)
					connectivityType = type;
				end
				varargout = {connectivityType};
			end
		end
	end

	methods
		function this = VolumeConnectivity (dims, type)
			this.dims = dims;

			[offsets{1:3}] = ndgrid(-1:1);
			this.offset = reshape(cat(4, offsets{:}), [], 3);
			if this.dims == 2
				this.offset = this.offset(this.offset(:,3)==0, 1:2);
			end
			n = sum(abs(this.offset),2);
			this.offset = this.offset(n > 0 & n <= type,:);

			if this.dims == 2
				switch type
					case 1
						this.connectivity = logical([0 1 0; 1 1 1; 0 1 0]);
					case 2
						this.connectivity = true(3,3);
				end
			else
				switch type
					case 1
						this.connectivity = logical(cat(3, [0 0 0; 0 1 0; 0 0 0], [0 1 0; 1 1 1; 0 1 0], [0 0 0; 0 1 0; 0 0 0]));
					case 2
						this.connectivity = logical(cat(3, [0 1 0; 1 1 1; 0 1 0], [1 1 1; 1 1 1; 1 1 1], [0 1 0; 1 1 1; 0 1 0]));
					case 3
						this.connectivity = true(3,3,3);
				end
			end
		end
	end
end
