classdef LabelRenderOptions < ni.render.options.RenderOptions
	properties (Access = public)
		alpha(1,1)		double = 0.6
	end

	methods
		function this = LabelRenderOptions (arg)
			arguments
				arg.?ni.render.options.LabelRenderOptions
			end

			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end

		function dataset = applyThresholds (this, dataset)
			arguments
				this(1,1)		ni.render.options.LabelRenderOptions %#ok<INUSA>
				dataset(1,1)	ni.dataset.Dataset
			end
		end

		function this = set.alpha (this, alpha)
			if isfinite(alpha)
				mustBeReal(alpha);
				mustBeGreaterThanOrEqual(alpha, 0);
				mustBeLessThanOrEqual(alpha, 1);
			else
				alpha = NaN;
			end
			this.alpha = alpha;
		end
	end

	methods (Access = protected)
		function rgba = renderMap (this, map, cdata, ~)
			% Determine color
			rgba = indexedColor(this, cdata, getLabels(this, map(1)));

			% Draw borders
			rgba = computeBorders(this, map(1), rgba, int32(cdata));
		end

		function [rgba, range] = computeColorbar (this, data)
			if isstring(data) || isnumeric(data)
				rgba = [0 0 0 0];
				range = [NaN NaN];
			else
				labels = getLabels(this, data);
				labels = labels([labels.active]);
				rgba = cat(1, labels.color);
				if ~isnan(this.alpha)
					rgba(:,4) = this.alpha;
				end
				range = string([labels.name]);
			end
		end
	end

	methods (Access = private)
		function label = getLabels (this, data)
			if isa(data, 'ni.dataset.Dataset')
				label = cat(2, data.rows.map.label);
			else
				label = data.label;
			end
		end

		function [rgb, valid] = indexedColor (this, data, label)
			label = label([label.active]);
			labelColor = cat(1, label.color);
			if ~isnan(this.alpha)
				labelColor(:,4) = this.alpha;
			end

			[valid, key] = ismember(data, [label.key]);
			rgb = zeros(length(valid), 4);
			rgb(valid,:) = labelColor(key(valid),:);
		end
	end
end
