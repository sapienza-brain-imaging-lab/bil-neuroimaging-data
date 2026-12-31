classdef MapRenderOptions < ni.render.options.RenderOptions
	properties (Access = public)
		colorGradient(1,1)		logical = true
		color(1,4)				double {mustBeReal, mustBeGreaterThanOrEqual(color,0), mustBeLessThanOrEqual(color,1)} = [1 1 1 1]
		colorMap(1,1)			ui.Colormap = "gray"
		colorLimit(1,2)			double {mustBeReal} = [NaN NaN]

		alphaGradient(1,1)		logical = false
		alpha(1,1)				double {mustBeReal, mustBeGreaterThanOrEqual(alpha,0), mustBeLessThanOrEqual(alpha,1)} = 1
		alphaLimit(1,2)			double {mustBeReal} = [0 NaN]
		alphaRange(1,2)			double {mustBeReal} = [0 1]

		threshold(1,1)			double {mustBeReal} = -Inf
		minClusterExtent(1,1)	double {mustBeInteger, mustBeNonnegative} = 0

		showBasins(1,1)			logical = false
		additive(1,1)			logical = true
	end

	methods
		function this = MapRenderOptions (arg, arg2)
			arguments
				arg.?ni.render.options.MapRenderOptions
				arg2.overlay(1,1)	logical = false
			end

			if arg2.overlay
				this.colorMap = "hot";
			end
			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end

		function dataset = applyThresholds (this, dataset)
			arguments
				this(1,1)		ni.render.options.MapRenderOptions
				dataset(1,1)	ni.dataset.Dataset
			end

			if this.threshold > -Inf
				dataset = extract(dataset, 'Rows', this.row);
				dataset = applyThreshold(dataset, this.threshold, ...
					'minClusterExtent',	this.minClusterExtent);
				if isscalar(this.row)
					this.row = 1;
				else
					this.row = [1,2];
				end
				this.threshold = -Inf;
				dataset.renderOptions = this;
			end
		end
	end

	methods (Access = protected)
		function rgba = renderMap (this, map, cdata, adata)
			% Show basins
			if this.showBasins
				cdata(map.clusterization.basinMap == 0) = NaN;
			end

			% Determine color
			if this.threshold == -Inf
				rgba = computeColors(this, cdata, min(cdata));
			else
				rgba = computeColors(this, cdata, this.threshold);
			end

			% Determine alpha
			rgba = computeAlpha(this, rgba, cdata, adata);

			% Draw borders
			rgba = computeBorders(this, map, rgba, double(cdata));
		end

		function [rgba, range] = computeColorbar (this, data)
			if isobject(data)
				data = data.data(:);
			end
			data = data(isfinite(data));
			if isempty(data)
				data = 0;
			end

			if this.colorGradient
				crange = computeColorLimits(this, data);
			else
				crange = [Inf, -Inf];
			end
			arange = computeAlphaLimits(this, data);
			minv = min(crange(1), arange(1));
			maxv = max(crange(2), arange(2));
			if isfinite(minv)
				range = linspace(minv, maxv, 256);
				rgba  = renderColorbar(this, range');
			else
				range = 0;
				rgba  = this.color .* [1, 1, 1, this.alpha];
			end
		end
	end

	methods (Access = private)
		function rgba = renderColorbar (this, cdata)
			% Determine color
			if this.threshold == -Inf
				rgba = computeColors(this, cdata, min(cdata));
			else
				rgba = computeColors(this, cdata, this.threshold);
			end

			% Determine alpha
			rgba = computeAlpha(this, rgba, cdata, []);
		end

		function [rgba, valid] = computeColors (this, data, nanThreshold)
			rgba = zeros(length(data), 4);
			if nanThreshold < 0
				extrapValue = nanThreshold - 1e-5;
			else
				extrapValue = 0;
			end
			if this.colorGradient
				[climit, data] = computeColorLimits(this, data);
				%valid = cdata > nanThreshold;		% Exclude voxels at the blob border
				valid = data > extrapValue;		% Include voxels at the blob border
				data  = (data - climit(1)) ./ max(diff(climit), eps);
				data  = range01(data);
				data  = ceil(data .* (this.colorMap.numColors-1)) + 1;
				rgba(valid,:) = this.colorMap.color(data(valid),:);
			else
				%valid = cdata > nanThreshold;		% Exclude voxels at the blob border
				valid = data > extrapValue;		% Include voxels at the blob border
				rgba(valid,:) = repmat(this.color, sum(valid), 1);
			end
		end

		function rgba = computeAlpha (this, rgba, data, adata)
			% Determine alpha
			if ~isempty(adata)
				data = adata;
			end
			if this.alphaGradient
				alimit = computeAlphaLimits(this, data);
				alph = (data - alimit(1)) ./ max(diff(alimit), eps);
				alph = range01(alph);
				alph = alph .* diff(this.alphaRange) + this.alphaRange(1);
				rgba(:,4) = rgba(:,4) .* alph;
				rgba(isnan(rgba(:,4)),4) = 0;
			else
				rgba(:,4) = rgba(:,4) .* this.alpha;
			end
		end

		function [climit, data] = computeColorLimits (this, data)
			climit = this.colorLimit;
			if isnan(climit(1))
				climit(1) = min([0; data(isfinite(data))]);
				data(data == -Inf, 1) = climit(1);
			end
			if isnan(climit(2))
				climit(2) = max([NaN; data(isfinite(data))]);
				data(data == Inf) = climit(2);
			end
		end

		function alimit = computeAlphaLimits (this, data)
			if this.alphaGradient
				alimit = this.alphaLimit;
				if isnan(alimit(1))
					alimit(1) = min([0; data]);
				end
				if isnan(alimit(2))
					alimit(2) = max(data);
				end
			else
				alimit = [Inf, -Inf];
			end
		end
	end
end

function col = range01 (col)
	col(col > 1) = 1;
	col(col < 0) = 0;
end
