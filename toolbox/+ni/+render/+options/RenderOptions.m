classdef (Abstract) RenderOptions < mixin.comparable & mixin.serializable
	properties (Access = public)
		row(1,:)			double {mustBeScalarOr2Items, mustBeInteger, mustBePositive} = 1
		border(1,1)			logical = false
		borderColor(1,4)	double {mustBeReal, mustBeGreaterThanOrEqual(borderColor,0), mustBeLessThanOrEqual(borderColor,1)} = [0 0 0 1]
		visible(1,1)		logical = true
	end

	methods (Access = public, Sealed)
		function rgba = render (this, map)
			arguments
				this(1,1)		ni.render.options.RenderOptions
				map(1,:)
			end

			if isempty(map)
				rgba = zeros(0,4);
				return;
			end
			if isa(map, 'ni.types.Dataset')
				mustBeScalar(map);
				map = getDataset(map);
				if this.row > map.dim(1)
					this.visible = false;
				end
			elseif isa(map, 'ni.dataset.Map')
				mustBeScalarOr2Items(map);
			else
				mustBeA(map, ["ni.dataset.Dataset","ni.dataset.Map"]);
			end
			if ~this.visible
				if isa(map, 'ni.dataset.Dataset')
					rgba = zeros(map.dim(2), 4);
				else
					rgba = zeros(numel(map(1).data(:)), 4);
				end
				return;
			end

			if isa(map, 'ni.dataset.Dataset')
				map = applyThresholds(this, map);
				cdata = map.data(this.row(1),:)';
				if length(this.row) > 1
					adata = map.data(this.row(2),:)';
				else
					adata = [];
				end
			else
				cdata = map(1).data(:);
				if length(map) > 1
					adata = map(2).data(:);
				else
					adata = [];
				end
			end

			rgba = renderMap(this, map, cdata, adata);
		end

		function [rgb, range] = colorbar (this, data)
			arguments
				this(1,1)	ni.render.options.RenderOptions
				data
			end

			if ~this.visible
				rgb = zeros(1,3);
				range = 0;
				return;
			end

			if isnumeric(data)
				data = validateNumericData(data);
			else
				mustBeDatasetOrMap(data);
			end
			[rgb, range] = computeColorbar(this, data);
			rgb = rgb(:,1:3) .* rgb(:,4);
		end
	end

	methods (Access = protected, Sealed)
		function rgba = computeBorders (this, map, rgba, cdata)
			% Draw borders
			if this.border
				if ~isinteger(cdata)
					cdata(cdata == 0) = NaN;
				end
				b = borders(getGeometry(map.space), cdata);
				rgba(b,:) = repmat(this.borderColor, sum(b(:)), 1);
			end
		end
	end

	methods (Access = protected, Abstract)
		rgba = renderMap(this, map, cdata, adata)
		[rgba, range] = computeColorbar(this, data)
	end
end

function data = validateNumericData (data)
	arguments
		data(1,2)	double {mustBeReal}
	end
end

function mustBeDatasetOrMap (val)
	mustBeA(val, ["ni.dataset.Dataset","ni.dataset.Map"]);
	mustBeScalar(val);
end

function mustBeScalar (val)
	arguments
		val(1,1) %#ok<INUSA>
	end
end

function mustBeScalarOr2Items (val)
	if length(val) ~= 2
		mustBeScalar(val);
	end
end
